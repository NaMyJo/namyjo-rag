from fastapi import FastAPI, UploadFile, File, Form
from pydantic import BaseModel
from rag import ingest_document, rag_answer, delete_document, stream_ollama_answer
from db import get_conn
from fastapi.middleware.cors import CORSMiddleware
import io
from docx import Document
from pypdf import PdfReader
from fastapi.responses import StreamingResponse

app = FastAPI()
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
def extract_text_from_file(filename, raw):
    lower_name = filename.lower()

    if lower_name.endswith((
        ".txt",
        ".md",
        ".dart",
        ".py",
        ".js",
        ".ts",
        ".html",
        ".css",
        ".json",
        ".yaml",
        ".yml",
    )):
        try:
            return raw.decode("utf-8")
        except UnicodeDecodeError:
            return raw.decode("cp949")

    if lower_name.endswith(".docx"):
        doc = Document(io.BytesIO(raw))
        return "\n".join(
            [p.text for p in doc.paragraphs if p.text.strip()]
        )

    if lower_name.endswith(".pdf"):
        reader = PdfReader(io.BytesIO(raw))
        texts = []

        for page in reader.pages:
            page_text = page.extract_text()
            if page_text:
                texts.append(page_text)

        return "\n\n".join(texts)

    raise ValueError("지원하지 않는 파일 형식입니다.")

class ChatRequest(BaseModel):
    question: str
    category: str
    history: list = []


@app.get("/")
def health():
    return {"status": "ok"}


@app.post("/upload")
async def upload_document(
    file: UploadFile = File(...),
    category: str = Form(...)
):
    raw = await file.read()
    content = extract_text_from_file(file.filename, raw)

    result = ingest_document(
        title=file.filename,
        category=category,
        content=content
    )

    return result


@app.post("/chat")
def chat(req: ChatRequest):
    return rag_answer(
        req.question,
        req.category,
        req.history
    )
@app.get("/documents")
def list_documents():
    conn = get_conn()
    cur = conn.cursor()

    cur.execute(
        """
        SELECT id, title, category, created_at
        FROM documents
        ORDER BY created_at DESC
        """
    )

    rows = cur.fetchall()

    cur.close()
    conn.close()

    return [
        {
            "id": row[0],
            "title": row[1],
            "category": row[2],
            "created_at": row[3]
        }
        for row in rows
    ]
    
@app.delete("/documents/{document_id}")
def remove_document(document_id: int):
    result = delete_document(document_id)
    return result


@app.get("/documents/{document_id}")
def get_document(document_id: int):
    conn = get_conn()
    cur = conn.cursor()

    cur.execute(
        """
        SELECT id, title, category, content, created_at
        FROM documents
        WHERE id = %s
        """,
        (document_id,)
    )

    row = cur.fetchone()

    cur.close()
    conn.close()

    if row is None:
        return {"message": "문서를 찾을 수 없습니다."}

    return {
        "id": row[0],
        "title": row[1],
        "category": row[2],
        "content": row[3],
        "created_at": row[4],
    }
    
@app.post("/chat/stream")
def chat_stream(req: ChatRequest):
    return StreamingResponse(
        stream_ollama_answer(
            req.question,
            req.category,
            req.history
        ),
        media_type="text/plain"
    )