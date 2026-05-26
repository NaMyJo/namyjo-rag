# NaMyJo RAG Development Log

이 문서는 NaMyJo RAG 프로젝트를 개발하면서 진행한 주요 의사결정, 오류 해결, UI 개선 과정을 정리한 개발 기록입니다.

---

## 1. 시작점

초기 목표는 개인 문서를 업로드하고, 그 내용을 기반으로 질문에 답변하는 RAG 웹앱을 만드는 것이었습니다.

처음에는 자기소개서 자료를 기반으로 자기소개서 문항을 작성하거나 수정하는 기능에 초점을 맞췄습니다. 이후 개발 과정에서 실제 코드 파일도 분석할 수 있도록 확장하면서, 프로젝트는 다음 두 가지 모드를 갖게 되었습니다.

```text
자소서 모드
개발 모드
```

---

## 2. Backend 구축

### 2.1 FastAPI 선택

백엔드는 FastAPI로 구성했습니다.

선택 이유는 다음과 같습니다.

- API 구조가 단순함
- Swagger 문서 자동 제공
- 파일 업로드 처리 용이
- StreamingResponse 지원
- Python 기반 RAG 로직과 자연스럽게 연결 가능

---

### 2.2 문서 업로드 API

`/upload` 엔드포인트를 통해 파일과 category를 함께 받도록 구현했습니다.

```text
file: UploadFile
category: Form
```

이를 통해 업로드 시점에 문서가 자소서용인지 개발용인지 구분할 수 있게 했습니다.

---

### 2.3 파일 형식 확장

처음에는 PDF와 TXT 중심이었으나, 개발 모드 추가 이후 코드 파일도 업로드할 수 있도록 확장했습니다.

추가한 확장자:

```text
.dart
.py
.js
.ts
.html
.css
.json
.yaml
.yml
```

---

### 2.4 Qdrant 연동

문서 chunk는 SentenceTransformer로 임베딩한 뒤 Qdrant에 저장했습니다.

Qdrant는 로컬 경로 방식으로 실행했습니다.

```python
QdrantClient(path="./qdrant_db")
```

이를 통해 별도 서버 실행 없이 개발 환경에서 벡터 검색을 테스트할 수 있었습니다.

---

### 2.5 PostgreSQL 연동

PostgreSQL은 원문 문서와 chunk 데이터를 관리하는 역할로 사용했습니다.

- `documents`: 문서 원문 저장
- `chunks`: chunk별 텍스트 저장

Qdrant에는 검색을 위한 vector와 payload를 저장하고, PostgreSQL에는 원문과 메타데이터를 보관했습니다.

---

## 3. Frontend 구축

### 3.1 Flutter Web 선택

프론트엔드는 Flutter Web으로 개발했습니다.

선택 이유는 다음과 같습니다.

- 데스크톱 웹앱 형태로 빠르게 구현 가능
- 단일 코드로 UI 구성 가능
- 애니메이션과 커스텀 UI 구현이 쉬움
- Dart 기반으로 상태 관리와 비동기 처리 가능

---

### 3.2 문서 목록 패널

왼쪽 사이드바에는 다음 기능을 배치했습니다.

- 파일 업로드
- 새로고침
- 문서 검색
- 모드별 문서 개수
- 문서 카드 목록
- 문서 삭제

문서 카드는 선택 시 프리뷰가 펼쳐지고, 다시 클릭하면 닫히도록 구현했습니다.

---

### 3.3 채팅 영역

오른쪽 영역에는 다음을 배치했습니다.

- 작업 모드 토글
- 대화 초기화 버튼
- 다크/라이트 모드 전환
- 채팅 메시지 리스트
- 로딩 상태 표시
- 입력창
- 전송/중지 버튼

---

## 4. 주요 오류와 해결

### 4.1 FilePicker 오류

문제:

```text
The static method 'pickFiles' can't be accessed through an instance.
```

해결:
`FilePicker.pickFiles` 방식으로 수정했습니다.

---

### 4.2 탭 이동 시 답변 중단

문제:
자소서 탭에서 답변 생성 중 개발 탭으로 이동하면 질문이 사라지거나 답변 생성이 중단되는 문제가 있었습니다.

해결:
질문 요청 시작 시점의 category를 `requestCategory`로 고정했습니다.

```dart
final requestCategory = category;
```

이후 스트리밍 응답은 현재 화면 category가 아니라 `requestCategory` 기준으로 저장했습니다.

---

### 4.3 채팅 내역 유지

문제:
브라우저를 종료하면 채팅 내역이 사라졌습니다.

해결:
`shared_preferences`를 적용해 모드별로 메시지를 저장했습니다.

```text
chat_messages_coverletter
chat_messages_dev
```

---

### 4.4 로딩 UI Overflow

문제:

```text
A RenderFlex overflowed by 99316 pixels on the bottom.
```

해결:
로딩 UI의 높이를 `SizedBox`로 제한하고 입력창 위에 배치했습니다.

---

### 4.5 햄스터 애니메이션 초기화 오류

문제:

```text
LateInitializationError: Field 'hamsterRun' has not been initialized.
```

해결:
`hamsterRun`, `hamsterBounce`, `hamsterTilt`를 모두 `initState()`에서 초기화했습니다.

---

### 4.6 FastAPI 연결 실패

문제:

```text
ClientException: Failed to fetch
```

원인:
FastAPI 서버가 실행되지 않은 상태였습니다.

해결:
백엔드 서버를 다시 실행했습니다.

```powershell
uvicorn main:app
```

---

## 5. UI 개선 과정

### 5.1 라이트 모드

라이트 모드는 연한 핑크톤을 중심으로 구성했습니다.

초기에는 기본 Flutter UI 느낌이 강했기 때문에 버튼, 카드, 입력창, 테두리를 핑크 계열로 통일했습니다.

---

### 5.2 다크 모드

다크 모드는 네이비 배경과 핑크 포인트를 조합했습니다.

흰색 카드가 너무 눈에 강해 보이는 문제가 있어, 완전한 흰색 대신 핑크빛이 도는 색상으로 변경했습니다.

---

### 5.3 코드 블록

기존 Markdown 코드 블록은 기본 스타일이라 앱 분위기와 맞지 않았습니다.

그래서 `CodeElementBuilder`를 만들어 다음을 개선했습니다.

- 다크모드 코드 블록 배경
- 핑크 테두리
- 언어 표시
- 복사 버튼
- NanumYeonJiCe 폰트 적용

---

### 5.4 햄스터 로딩

기존 로딩 문구는 일반적인 텍스트였습니다.

이를 햄스터 이미지와 애니메이션 점 표시로 바꿨습니다.

```text
햄스터 + 답변 생성 중입니다. . .
```

애니메이션은 Flutter 코드에서 구현했습니다.

- 점 개수 변화
- 햄스터 좌우 이동
- 햄스터 위아래 bounce
- 미세한 회전

---

## 6. 코드 리뷰

### 6.1 Backend

좋았던 점:

- API 구조가 단순하고 명확함
- 업로드, 조회, 삭제, 채팅, 스트리밍이 분리됨
- Qdrant와 PostgreSQL 역할 분리가 명확함
- category 기반으로 검색 범위를 제한함

개선할 점:

- DB 비밀번호를 코드에서 제거해야 함
- `.env` 사용 필요
- 파일 형식 오류 처리 개선 필요
- 코드 파일용 chunking 전략 분리 필요

---

### 6.2 Frontend

좋았던 점:

- Flutter 하나로 전체 웹 UI 구현
- 모드별 채팅 분리
- 스트리밍 답변 처리
- shared_preferences로 채팅 복원
- Markdown 코드 렌더링 커스터마이징

개선할 점:

- `main.dart`가 너무 커짐
- 상태 관리 로직 분리 필요
- UI 위젯 컴포넌트화 필요
- loading 상태를 모드별로 관리하면 더 안정적

---

## 7. GitHub 업로드 전 체크리스트

### 반드시 제거해야 할 것

- DB 비밀번호
- 개인 경로
- 테스트용 민감 파일
- 로컬 DB 파일이 불필요하면 제외

### `.gitignore` 추천

```gitignore
backend/.venv/
backend/__pycache__/
backend/qdrant_db/
.env
*.pyc
.DS_Store
frontend/build/
frontend/.dart_tool/
```

---

## 8. 향후 리팩토링 방향

### Backend

```text
main.py
rag.py
db.py
config.py
schemas.py
services/
```

### Frontend

```text
lib/
  main.dart
  models/
  services/
  widgets/
  screens/
  theme/
```

---

## 9. 회고

이 프로젝트는 단순한 RAG 실습이 아니라, 실제 개인 작업 흐름에 맞춘 AI 도구를 만드는 과정이었습니다.

처음에는 자기소개서 문서 기반 챗봇으로 출발했지만, 개발 과정에서 코드 파일 업로드와 개발 모드가 추가되며 더 넓은 개인 지식 관리 도구로 확장되었습니다.

특히 UI 개선 과정에서 기능만큼이나 사용 경험이 중요하다는 점을 확인했습니다. 답변 생성 중인 상태를 햄스터 로딩으로 바꾼 것처럼, 작은 UX 요소도 앱의 완성도를 크게 높일 수 있었습니다.

또한 스트리밍 응답, 탭 이동 중 상태 유지, 채팅 내역 저장 등 실제 사용 중 발생할 수 있는 문제를 하나씩 해결하면서 프로젝트의 안정성을 높였습니다.
