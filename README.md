<img width="816" height="123" alt="image" src="https://github.com/user-attachments/assets/549e1451-e7f5-4b94-9546-b03fb9cd0058" /># NaMyJo RAG

### 개인 문서 기반 맞춤형 AI 질의응답 서비스

> **Flutter Web · FastAPI · PostgreSQL · Qdrant · Ollama(Qwen3:8B)** 기반의 개인 맞춤형 RAG(Retrieval-Augmented Generation) 시스템
> 

---

## 📌 프로젝트 소개

NaMyJo RAG는 **개인 문서를 기반으로 질문에 답변하는 맞춤형 AI 서비스**입니다. 생성형 AI 사용 시 매번 동일한 맥락과 배경을 반복 설명해야 하는 비효율을 느꼈고, 이를 해결하기 위해 **자기소개서 및 개발 문서를 기억하는 개인 AI 시스템**을 직접 구현했습니다.

특히 사용 목적이 다른 문서를 효율적으로 활용하기 위해 **‘자소서’와 ‘개발’ 모드를 분리**하였으며, PDF·TXT뿐 아니라 **Dart, Python 코드 파일까지 업로드 가능한 구조**로 확장하여 개발 문서 기반 질의응답도 가능하도록 구현했습니다.

단순 기능 구현에 그치지 않고, 사용자가 장시간 사용해도 불편함이 없도록 **다크모드, 스트리밍 응답, Markdown 코드 렌더링, 햄스터 로딩 UX 등 사용자 경험 개선에도 집중**했습니다.

---

## 👨‍💻 프로젝트 기간

```
2026.05 ~ 진행중
```

---

## 🔗 프로젝트 링크

### Notion

```
https://bit.ly/namyjo-rag-notion 
```

### Demo (Vercel)

```
https://namyjo-rag.vercel.app/
```

> 현재 Demo 버전은 Frontend 시연용이며, Backend(FastAPI + Ollama)는 로컬 환경에서 동작합니다.
> 

(로컬 환경에서 시연하지 않을 시 답변 내 오류 발생)
