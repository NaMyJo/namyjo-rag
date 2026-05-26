# NaMyJo RAG

> Flutter Web과 FastAPI를 기반으로 만든 개인 문서 RAG 프로젝트입니다.  
> 자기소개서 자료와 개발 코드/문서를 업로드한 뒤, 로컬 LLM과 벡터 검색을 활용해 문맥 기반 답변을 생성하는 웹 애플리케이션입니다.

---

## 1. 프로젝트 개요

NaMyJo RAG는 개인 문서와 개발 자료를 기반으로 질문에 답변하는 개인용 RAG(Retrieval-Augmented Generation) 서비스입니다. 단순 문서 저장 앱이 아니라, 업로드한 문서를 벡터화하고 질문과 관련된 문맥을 검색한 뒤 Ollama 기반 로컬 LLM에 전달해 답변을 생성하도록 설계했습니다.

초기 목표는 자기소개서 작성 보조였지만, 개발 과정에서 코드 파일(`.dart`, `.py` 등)도 업로드할 수 있도록 확장하면서 **자소서 모드**와 **개발 모드**를 분리한 개인 지식 기반 챗봇 형태로 발전시켰습니다.

---

## 2. 주요 기능

### 2.1 문서 업로드

지원 파일 형식은 다음과 같습니다.

```text
txt, md, pdf, docx, dart, py, js, ts, java
```

초기에는 PDF와 TXT 위주였지만, 개발 모드에서 실제 코드 리뷰와 구조 분석을 하기 위해 Dart, Python, JavaScript, TypeScript, Java 파일까지 확장했습니다.

업로드된 파일은 FastAPI 서버에서 텍스트로 추출된 뒤 PostgreSQL과 Qdrant에 저장됩니다.

---

### 2.2 자소서 / 개발 모드 분리

상단의 작업 모드 토글을 통해 `자소서`와 `개발` 모드를 구분했습니다.

**자소서 모드**

- 자기소개서 문항 작성
- 지원동기/입사 후 포부 보완
- 문장 수정 및 분량 조절
- 경험 과장 방지

**개발 모드**

- 업로드한 코드 파일 분석
- 오류 메시지 설명
- Flutter/FastAPI 구조 리뷰
- 단계별 구현 방법 안내

모드별로 문서 목록과 채팅 내역을 분리하여 서로 다른 목적의 대화를 독립적으로 관리할 수 있도록 했습니다.

---

### 2.3 스트리밍 답변

FastAPI의 `/chat/stream` 엔드포인트와 Flutter의 stream 수신 로직을 연결하여 답변이 한 번에 출력되는 것이 아니라 생성되는 즉시 화면에 표시되도록 구현했습니다.

이를 통해 사용자는 긴 답변을 기다리는 동안에도 생성 과정을 확인할 수 있습니다.

---

### 2.4 답변 중지 기능

답변 생성 시간이 길어지는 경우를 고려해 `중지` 버튼을 구현했습니다.

답변 생성 중에는 전송 버튼이 중지 버튼으로 바뀌며, 사용자가 중지를 누르면 현재 스트림 구독을 취소하고 생성이 중단되었다는 메시지를 남깁니다.

---

### 2.5 채팅 내역 유지

초기에는 탭을 이동하거나 앱을 껐다 켜면 채팅 내역이 사라지는 문제가 있었습니다. 이를 해결하기 위해 Flutter의 `shared_preferences`를 사용했습니다.

저장 키는 모드별로 분리했습니다.

```text
chat_messages_coverletter
chat_messages_dev
```

이 구조를 통해 브라우저를 종료한 뒤 다시 실행해도 자소서 모드와 개발 모드의 채팅 내역이 각각 복원되도록 했습니다.

---

### 2.6 문서 프리뷰

왼쪽 문서 목록에서 문서를 클릭하면 해당 문서의 본문 일부를 확인할 수 있도록 프리뷰 기능을 추가했습니다.

긴 문서도 확인할 수 있도록 `SingleChildScrollView`를 적용했습니다.

---

### 2.7 Markdown 및 코드 블록 렌더링

개발 모드에서는 코드 설명이 자주 포함되기 때문에 `flutter_markdown`을 사용해 Markdown 답변을 렌더링했습니다.

특히 코드 블록은 별도 `CodeElementBuilder`를 만들어 다음 기능을 구현했습니다.

- 코드 블록 배경 분리
- 언어 라벨 표시
- 코드 복사 버튼
- 사용자 지정 폰트 적용
- 다크모드 색상 적용

---

## 3. 기술 스택

### Frontend

```text
Flutter Web
Dart
http
file_picker
shared_preferences
flutter_markdown
NanumYeonJiCe Font
```

### Backend

```text
FastAPI
Uvicorn
PostgreSQL
Qdrant
SentenceTransformers
Ollama
Qwen
pypdf
python-docx
```

### 주요 패키지

Flutter `pubspec.yaml`에는 파일 선택, HTTP 통신, 로컬 저장, Markdown 렌더링을 위한 패키지를 추가했습니다.

```yaml
dependencies:
  flutter:
    sdk: flutter
  http: ^1.6.0
  file_picker: ^11.0.2
  shared_preferences: ^2.5.5
  flutter_markdown: ^0.7.7+1
```

백엔드에서는 FastAPI, Qdrant, PostgreSQL, SentenceTransformers, Ollama API 호출을 위한 패키지를 사용했습니다.

```text
fastapi
uvicorn
qdrant-client
psycopg2-binary
requests
sentence-transformers
python-multipart
```

---

## 4. 시스템 아키텍처

```text
Flutter Web
   ↓ HTTP / Multipart / Stream
FastAPI
   ↓
문서 텍스트 추출
   ↓
PostgreSQL 원문 저장
   ↓
Chunk 분할
   ↓
SentenceTransformer 임베딩
   ↓
Qdrant Vector DB 저장
   ↓
사용자 질문 입력
   ↓
Qdrant 유사 문서 검색
   ↓
Ollama Qwen 모델 프롬프트 전달
   ↓
스트리밍 답변 반환
   ↓
Flutter UI 출력
```

---

## 5. Backend 개발 과정

### 5.1 FastAPI 엔드포인트

FastAPI 서버는 다음 엔드포인트를 제공합니다.

```text
GET     /
POST    /upload
POST    /chat
GET     /documents
DELETE  /documents/{document_id}
GET     /documents/{document_id}
POST    /chat/stream
```

Swagger UI를 통해 API 동작을 확인했습니다.

```text
http://127.0.0.1:8000/docs
```

---

### 5.2 파일 텍스트 추출

`main.py`의 `extract_text_from_file()`에서 파일 형식에 따라 텍스트 추출 방식을 분기했습니다.

- 텍스트 계열 파일: `utf-8`, 실패 시 `cp949`
- DOCX: `python-docx`
- PDF: `pypdf`

개발 모드 확장을 위해 `.dart`, `.py`, `.js`, `.ts`, `.html`, `.css`, `.json`, `.yaml`, `.yml`도 텍스트 파일처럼 읽도록 수정했습니다.

---

### 5.3 문서 저장과 Chunking

업로드된 문서는 PostgreSQL의 `documents` 테이블에 원문이 저장되고, 일정 크기로 나뉜 chunk는 `chunks` 테이블에 저장됩니다.

현재 chunk 설정은 다음과 같습니다.

```python
chunk_size = 700
overlap = 120
```

문맥 손실을 줄이기 위해 overlap을 둔 방식입니다.

---

### 5.4 Vector DB

Qdrant는 로컬 경로 기반으로 사용했습니다.

```python
qdrant = QdrantClient(path="./qdrant_db")
```

컬렉션 이름은 `personal_rag`이며, 벡터 차원은 임베딩 모델에 맞춰 384로 설정했습니다.

```python
VectorParams(size=384, distance=Distance.COSINE)
```

---

### 5.5 임베딩 모델

임베딩 모델은 다국어 문서를 처리하기 위해 다음 모델을 사용했습니다.

```python
sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2
```

한국어 자기소개서 문서와 개발 문서가 함께 들어가기 때문에 다국어 지원이 가능한 모델을 선택했습니다.

---

### 5.6 Ollama 연동

LLM 응답 생성은 Ollama API를 호출하는 방식으로 구성했습니다.

```text
http://localhost:11434/api/generate
```

사용 모델은 다음과 같습니다.

```text
qwen3:8b
```

응답 품질과 안정성을 위해 temperature는 낮게 설정했습니다.

```python
temperature = 0.3
num_predict = 2000
```

---

## 6. Frontend 개발 과정

### 6.1 Flutter Web 구조

프론트엔드는 단일 `main.dart` 중심으로 구성했습니다.

주요 상태는 다음과 같습니다.

```dart
List<Message> messages
Map<String, List<Message>> modeMessages
List<dynamic> documents
String category
bool loading
bool isDarkMode
```

이를 통해 문서 목록, 채팅, 모드 전환, 테마, 로딩 상태를 관리했습니다.

---

### 6.2 파일 업로드 UI

`file_picker`를 사용해 웹에서 파일을 선택하고, `http.MultipartRequest`로 FastAPI 서버에 전송했습니다.

업로드 시 현재 선택된 모드(`coverletter`, `dev`)를 함께 전송하여 문서의 카테고리를 분리했습니다.

---

### 6.3 모드별 채팅 분리

자소서 모드와 개발 모드의 채팅이 섞이지 않도록 `modeMessages`를 도입했습니다.

```dart
Map<String, List<Message>> modeMessages = {
  'coverletter': <Message>[],
  'dev': <Message>[],
};
```

탭 이동 시 이전 모드의 메시지를 저장하고, 새 모드의 메시지를 불러오는 구조로 개선했습니다.

---

### 6.4 탭 이동 중 답변 중단 문제 해결

개발 중 자소서 탭에서 답변 생성 중 개발 탭으로 이동하면 답변이 사라지거나 중단되는 문제가 있었습니다.

이를 해결하기 위해 질문 시작 시점의 카테고리를 `requestCategory`로 고정했습니다.

```dart
final requestCategory = category;
```

스트리밍 응답도 현재 화면의 모드가 아니라 요청 시작 시점의 모드에 저장되도록 했습니다.

---

### 6.5 채팅 내역 저장

`shared_preferences`를 사용해 모드별 채팅 내역을 로컬에 저장했습니다.

```dart
await prefs.setStringList(
  'chat_messages_$targetCategory',
  data,
);
```

브라우저를 종료하고 다시 실행해도 이전 대화가 유지됩니다.

---

### 6.6 Markdown 코드 블록 개선

개발 질문에는 코드가 자주 포함되기 때문에 Markdown 답변을 그대로 보여주는 것보다 코드 블록을 별도 UI로 감싸는 것이 필요했습니다.

`CodeElementBuilder`를 별도로 만들어 코드 블록의 색상, 복사 버튼, 폰트, 테두리를 제어했습니다.

---

## 7. UI/UX 제작 과정

### 7.1 라이트 모드

라이트 모드는 연한 핑크톤을 중심으로 구성했습니다.

```text
#FF9EB8
#FFAFC4
#FFC0D0
#FFD0DC
#FFE1E8
#FFFFFF
```

라이트 모드는 다음 방향으로 디자인했습니다.

- 전체 배경: 연한 핑크
- 카드: 흰색 또는 연핑크
- 테두리: 부드러운 핑크
- 버튼: 핑크 포인트
- 문서 카드: 둥근 모서리와 은은한 그림자

---

### 7.2 다크 모드

다크 모드는 네이비 배경에 핑크 포인트를 조합했습니다.

초기에는 버튼과 카드가 너무 흰색이라 눈에 강하게 보이는 문제가 있었습니다. 이를 개선하기 위해 다크모드에서도 완전한 흰색 대신 핑크빛이 도는 배경을 적용했습니다.

---

### 7.3 채팅 버블

사용자 메시지는 ChatGPT 스타일에 가깝게 연회색 버블로 변경했습니다.

AI 답변은 Markdown 렌더링을 위해 넓은 카드형 버블로 표시했습니다.

---

### 7.4 햄스터 로딩 UX

답변 생성 중이라는 상태를 단순한 CircularProgressIndicator 대신 햄스터 로딩 UI로 변경했습니다.

```text
햄스터 이미지 + 답변 생성 중입니다. . .
```

점(`.`)은 Flutter 코드에서 애니메이션으로 처리하고, 햄스터는 `AnimationController`를 사용해 움직이는 느낌을 주었습니다.

적용한 움직임은 다음과 같습니다.

- 위아래 bounce
- 좌우 이동
- 미세한 회전

---

## 8. 디버깅 및 문제 해결

### 8.1 FastAPI 연결 실패

문제:

```text
ClientException: Failed to fetch
uri=http://127.0.0.1:8000/documents
```

원인: FastAPI 서버가 실행되지 않았거나 8000번 포트에 연결되지 않은 상태였습니다.

해결:

```powershell
cd backend
.\.venv\Scripts\activate
uvicorn main:app
```

---

### 8.2 RenderFlex Overflow

문제:

```text
A RenderFlex overflowed by 99316 pixels on the bottom
```

원인: 로딩 UI 높이와 정렬 구조가 잘못되어 화면 영역을 초과했습니다.

해결: 로딩 UI를 `SizedBox`로 감싸 높이를 제한하고, 입력창 근처에 자연스럽게 배치했습니다.

---

### 8.3 LateInitializationError

문제:

```text
LateInitializationError: Field 'hamsterRun' has not been initialized
```

원인: `hamsterRun` 애니메이션 변수를 선언했지만 `initState()`에서 초기화하지 않았습니다.

해결: `hamsterBounce`, `hamsterRun`, `hamsterTilt`를 모두 `initState()`에서 초기화했습니다.

---

### 8.4 파일 선택 API 오류

문제:

```text
The static method 'pickFiles' can't be accessed through an instance.
```

해결:

```dart
FilePicker.pickFiles(...)
```

---

### 8.5 다크모드 이미지 배경 문제

햄스터 PNG를 적용했을 때 배경이 보이는 문제가 있었습니다. 원인은 PNG가 실제 투명 배경이 아니라 체크무늬 배경이 포함된 이미지였기 때문입니다.

해결: 배경을 제거한 투명 PNG를 다시 제작해 적용했습니다.

---

### 8.6 Markdown 코드 블록 색상 문제

AI 답변 중 코드 블록 주변에 원하지 않는 하늘색 배경이 표시되는 문제가 있었습니다.

해결: AI 답변 버블 배경과 `CodeElementBuilder`의 코드 블록 배경을 분리하고, 다크모드 기준 색상을 재정의했습니다.

---

## 9. 코드 리뷰

### 9.1 개선된 점

- FastAPI와 Flutter가 명확히 분리됨
- 문서 업로드, 검색, 삭제 API 구조가 단순함
- Qdrant와 PostgreSQL을 함께 사용해 원문과 벡터를 분리 저장
- 모드별 문서/채팅 분리
- 스트리밍 응답으로 사용자 경험 향상
- Markdown 코드 블록 복사 기능 추가
- 로컬 LLM 기반으로 개인 문서 활용 가능

---

### 9.2 개선이 필요한 점

#### 1. DB 접속 정보 분리

DB 접속 정보는 코드에 직접 두지 않고 `.env`로 분리해야 합니다.

```python
import os
from dotenv import load_dotenv

load_dotenv()

password = os.getenv("DB_PASSWORD")
```

`.gitignore`에 `.env`를 추가해야 합니다.

--이는 추가하여 접속 정보를 분리한 상태입니다.(26.05.27)
---

#### 2. 백엔드 예외 처리

지원하지 않는 파일 형식이 들어오면 `ValueError`가 발생합니다. 이를 FastAPI의 `HTTPException`으로 바꾸면 클라이언트에서 더 명확한 에러 메시지를 받을 수 있습니다.

---

#### 3. 코드 파일용 Chunking

현재 chunking은 문자 수 기준입니다. 코드 파일의 경우 함수나 클래스 단위로 자르는 방식이 더 적합합니다.

---

#### 4. 프론트엔드 구조 분리

현재 Flutter 상태가 `main.dart` 하나에 많이 집중되어 있습니다.

향후에는 다음과 같이 분리할 수 있습니다.

```text
models/
services/
widgets/
screens/
theme/
```

---

## 10. 실행 방법

### Backend

```powershell
cd backend
.\.venv\Scripts\activate
uvicorn main:app
```

FastAPI 문서:

```text
http://127.0.0.1:8000/docs
```

### Frontend

```powershell
cd frontend
flutter pub get
flutter run -d chrome
```

### Ollama

```powershell
ollama run qwen3:8b
```

---

## 11. GitHub 업로드 전 체크리스트(완료)

반드시 제외해야 할 항목:

- DB 비밀번호
- `.env`
- `.venv`
- `qdrant_db`
- `__pycache__`
- Flutter build 산출물

추천 `.gitignore`:

```gitignore
backend/.venv/
backend/__pycache__/
backend/qdrant_db/
.env
*.pyc
frontend/build/
frontend/.dart_tool/
```

---

## 12. 향후 개선 계획

- `.env` 기반 환경변수 관리
- 프론트엔드 폴더 구조 리팩토링
- 코드 파일 전용 chunking 적용
- 문서별 선택 질의 기능
- 채팅 세션 여러 개 관리
- 문서별 태그 기능
- 검색 결과 출처 표시 강화
- Docker Compose 구성
- 배포 환경 구성
- 로그인 및 개인 사용자별 문서 분리

---

## 13. 프로젝트 요약

NaMyJo RAG는 개인 문서와 개발 자료를 기반으로 답변을 생성하는 Flutter + FastAPI 기반 RAG 웹 애플리케이션입니다.

자기소개서 작성 보조와 개발 문서 분석이라는 두 가지 사용 목적을 하나의 인터페이스 안에서 분리해 제공하며, 로컬 LLM과 벡터 DB를 활용해 개인화된 답변을 생성합니다.

이 프로젝트는 RAG 구조 구현뿐 아니라, 실제 사용성을 고려한 UI/UX 개선, 스트리밍 응답, 문서 관리, 코드 렌더링, 채팅 저장까지 포함한 개인 AI 도구 제작 과정입니다.
