import requests
from sentence_transformers import SentenceTransformer
from qdrant_client import QdrantClient
from qdrant_client.models import Distance, VectorParams, PointStruct, Filter, FieldCondition, MatchValue
from db import get_conn
import json

import os
from dotenv import load_dotenv

load_dotenv()

OLLAMA_URL = os.getenv("OLLAMA_URL")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL")
COLLECTION = "personal_rag"
EMBED_MODEL_NAME = "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"

embed_model = SentenceTransformer(EMBED_MODEL_NAME)
qdrant = QdrantClient(path="./qdrant_db")


def init_qdrant():
    collections = qdrant.get_collections().collections
    names = [c.name for c in collections]

    if COLLECTION not in names:
        qdrant.create_collection(
            collection_name=COLLECTION,
            vectors_config=VectorParams(size=384, distance=Distance.COSINE),
        )


def chunk_text(text, chunk_size=700, overlap=120):
    chunks = []
    start = 0

    while start < len(text):
        end = start + chunk_size
        chunk = text[start:end].strip()

        if chunk:
            chunks.append(chunk)

        start = end - overlap

    return chunks


def embed(text):
    return embed_model.encode(text).tolist()


def ingest_document(title, category, content):
    init_qdrant()

    conn = get_conn()
    cur = conn.cursor()

    cur.execute(
        """
        INSERT INTO documents (title, category, content)
        VALUES (%s, %s, %s)
        RETURNING id
        """,
        (title, category, content)
    )

    document_id = cur.fetchone()[0]
    chunks = chunk_text(content)

    points = []

    for idx, chunk in enumerate(chunks):
        cur.execute(
            """
            INSERT INTO chunks (document_id, category, chunk_index, content)
            VALUES (%s, %s, %s, %s)
            RETURNING id
            """,
            (document_id, category, idx, chunk)
        )

        chunk_id = cur.fetchone()[0]

        points.append(
            PointStruct(
                id=chunk_id,
                vector=embed(chunk),
                payload={
                    "document_id": document_id,
                    "chunk_id": chunk_id,
                    "title": title,
                    "category": category,
                    "content": chunk
                }
            )
        )

    if points:
        qdrant.upsert(
            collection_name=COLLECTION,
            points=points
        )

    conn.commit()
    cur.close()
    conn.close()

    return {
        "document_id": document_id,
        "chunks": len(chunks)
    }


def search_chunks(question, category, top_k=5):
    init_qdrant()

    query_vector = embed(question)

    results = qdrant.query_points(
        collection_name=COLLECTION,
        query=query_vector,
        limit=top_k,
        query_filter=Filter(
            must=[
                FieldCondition(
                    key="category",
                    match=MatchValue(value=category)
                )
            ]
        )
    )

    return [r.payload for r in results.points]

def ask_ollama(
    question,
    contexts,
    mode,
    chat_history=None
):
    context_text = "\n\n---\n\n".join(
        [
            f"[출처: {c['title']}]\n{c['content']}"
            for c in contexts
        ]
    )

    if mode == "coverletter":
        system_rule = """
너는 자기소개서 작성 보조자다.

규칙:
- 반드시 제공된 자료를 우선 근거로 사용
- 경험 과장 금지
- 직무 적합성 중심
- 한국어 자연스럽게 작성
- 사용자의 후속 요청(짧게, 길게, 강조 등)을 반영
"""
    else:
        system_rule = """
너는 개발 RAG 보조자다.

규칙:
- 프로젝트 문서를 우선 근거로 사용
- 단계별 설명
- 추측 금지
- 관련 파일이나 원인 설명
"""

    history_text = ""

    if chat_history:
        history_text = "\n".join(
            [
                f"{msg['role']}: {msg['content']}"
                for msg in chat_history[-8:]
            ]
        )

    prompt = f"""
{system_rule}

[이전 대화]
{history_text}

[참고 문서]
{context_text}

[현재 질문]
{question}

[답변]
"""

    response = requests.post(
        f"{OLLAMA_URL}/api/generate",
        json={
            "model": OLLAMA_MODEL,
            "prompt": prompt,
            "stream": False,
            "options": {
                "temperature": 0.3,
                "num_predict": 2000
            }
        },
        timeout=1200
    )

    response.raise_for_status()

    return response.json()["response"]
def rag_answer(
    question,
    category,
    chat_history=None
):
    contexts = search_chunks(
        question,
        category
    )

    answer = ask_ollama(
        question,
        contexts,
        category,
        chat_history
    )

    sources = [
        {
            "title": c["title"],
            "document_id":
                c["document_id"],
            "chunk_id":
                c["chunk_id"]
        }
        for c in contexts
    ]

    return {
        "answer": answer,
        "sources": sources
    }
def delete_document(document_id):
    conn = get_conn()
    cur = conn.cursor()

    # chunk id 가져오기
    cur.execute(
        """
        SELECT id
        FROM chunks
        WHERE document_id = %s
        """,
        (document_id,)
    )

    chunk_ids = [row[0] for row in cur.fetchall()]

    # Qdrant 삭제
    if chunk_ids:
        qdrant.delete(
            collection_name=COLLECTION,
            points_selector=chunk_ids
        )

    # chunks 삭제
    cur.execute(
        """
        DELETE FROM chunks
        WHERE document_id = %s
        """,
        (document_id,)
    )

    # document 삭제
    cur.execute(
        """
        DELETE FROM documents
        WHERE id = %s
        """,
        (document_id,)
    )

    conn.commit()

    cur.close()
    conn.close()

    return {
        "message": "삭제 완료",
        "document_id": document_id
    }

def stream_ollama_answer(question, category, chat_history=None):
    contexts = search_chunks(question, category)

    context_text = "\n\n---\n\n".join(
        [f"[출처: {c['title']}]\n{c['content']}" for c in contexts]
    )

    if category == "coverletter":
        system_rule = """
너는 자기소개서 작성 보조자다.
제공된 자료를 우선 근거로 사용하고, 경험을 과장하지 않는다.
한국어로 자연스럽게 답변한다.
"""
    else:
        system_rule = """
너는 개발 RAG 보조자다.
프로젝트 문서를 우선 근거로 사용하고, 단계별로 설명한다.
불확실하면 확인이 필요한 부분을 구분한다.
"""

    history_text = ""
    if chat_history:
        history_text = "\n".join(
            [f"{m['role']}: {m['content']}" for m in chat_history[-8:]]
        )

    prompt = f"""
{system_rule}

[이전 대화]
{history_text}

[참고 문서]
{context_text}

[현재 질문]
{question}

[답변]
"""

    response = requests.post(
        "http://localhost:11434/api/generate",
        json={
            "model": OLLAMA_MODEL,
            "prompt": prompt,
            "stream": True,
            "options": {
                "temperature": 0.3,
                "num_predict": 2000
            }
        },
        stream=True,
        timeout=1200
    )

    response.raise_for_status()

    for line in response.iter_lines():
        if not line:
            continue

        data = json.loads(line.decode("utf-8"))

        if "response" in data:
            yield data["response"]

        if data.get("done"):
            break