# Self-Infinity

GAI3008-01 기말 프로젝트. 목차는 [제출용 README 틀](https://github.com/hongsw/gai3008-final-starter/blob/main/docs/guide/submission-checklist.md)의 7개를 따랐습니다.

언어: **한국어** · [English](docs/README.en.md) · [中文](docs/README.zh.md). 더 긴 영어 기술 소개는 [docs/overview.en.md](docs/overview.en.md)에 있습니다. 스크린샷도 세 언어로 있습니다([docs/screenshots/en/](docs/screenshots/en/), [docs/screenshots/zh/](docs/screenshots/zh/)).

목차: [1. 앱 소개](#1-앱-소개) · [2. 문제와 목적](#2-문제와-목적) · [3. 사용 기술](#3-사용-기술) · [4. 설계와 구현](#4-설계와-구현) · [5. 검증과 고찰](#5-검증과-고찰) · [6. 실행 방법](#6-실행-방법) · [7. 참고 자료와 AI 사용 기록](#7-참고-자료와-ai-사용-기록)

---

## 1. 앱 소개

**Self-Infinity: 내 말로 설명해야 통과하는 공부 앱**

배우고 싶은 것을 한 줄로 적으면 코스가 만들어지고, 인생 나무에 노드로 달립니다. 노드를 깨려면 AI 심사관에게 내 말로 설명해야 합니다. 심사관은 처음 배우는 사람처럼 되묻고, 내가 막힌 곳이 곧 아직 모르는 곳입니다. 통과하면 노드가 금색으로 바뀌고 경험치가 오릅니다. 떨어지면 빠진 점을 내가 한 말 옆에 보여 주고, 그 반성은 교훈 카드가 되어 다음 심사에서 다시 나옵니다.

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screenshots/home.png" alt="인생 나무" width="200"><br><sub>홈: 인생 나무</sub></td>
    <td align="center" width="33%"><img src="docs/screenshots/audit.png" alt="심사" width="200"><br><sub>심사: 내 말로 설명</sub></td>
    <td align="center" width="33%"><img src="docs/screenshots/passed.png" alt="통과" width="200"><br><sub>판정: 통과</sub></td>
  </tr>
</table>

---

## 2. 문제와 목적

- **누구**: 강의 영상과 AI 요약으로 혼자 시험을 준비하는 대학생
- **어떤 순간**: 시험 전날, 다 읽었는데 친구에게 설명하려니 말이 막힐 때
- **근거**: “'처음 배운 적이 없다, 작은 것부터 말하라'고 되물어서 객관식보다 모르는 부분이 잘 드러났다.” — 사용자 A (시험 전날 벼락치기 대학생)
- **목적**: 공부를 마친 직후, 정말 이해했는지 말로 설명해 확인할 수 있게 한다
- **이뤘는지 판단하는 기준**: 실기기 테스트 5명 중 4명이 도움 없이 심사 1번을 끝내고, 자기가 막힌 곳을 1개 말한다

자세한 계획은 [docs/goal.md](docs/goal.md)에 있습니다.

---

## 3. 사용 기술

| 기술 | 어디에 | 파일 |
|---|---|---|
| Future · async/await | 코스 불러오기, 설명을 보내고 판정 기다리기 | [`app/lib/api/http_api.dart`](app/lib/api/http_api.dart) |
| StatelessWidget · StatefulWidget | 오류 화면은 바뀌는 값이 없어서 Stateless, 심사 화면은 대화가 늘어나서 Stateful | [`widgets/error_view.dart`](app/lib/widgets/error_view.dart), [`features/audit/audit_scene.dart`](app/lib/features/audit/audit_scene.dart) |
| Form · TextFormField 검증 | 로그인(이메일 형식, 비밀번호), 비밀번호 설정, 노드 이름. 틀리면 그 칸 아래에 이유가 나오고 서버를 부르지 않음 | [`features/auth/sign_in_scene.dart`](app/lib/features/auth/sign_in_scene.dart), [`set_password_scene.dart`](app/lib/features/auth/set_password_scene.dart), [`skill/edit_node.dart`](app/lib/features/skill/edit_node.dart) |
| FutureBuilder 4상태 | 노드 정보 창: 로딩 · 오류 · 빈 · 데이터 | [`features/map/node_sheet.dart`](app/lib/features/map/node_sheet.dart) |
| Provider (ChangeNotifier) | `AppState`: 심사가 끝나면 홈의 인생 나무와 왼쪽 패널(경험치)이 같이 다시 읽음 | [`app/lib/app/app_state.dart`](app/lib/app/app_state.dart), [`app/providers.dart`](app/lib/app/providers.dart) |
| 서버 읽기 · 쓰기 | **json-server 대신 직접 만든 FastAPI 서버** (아래) | [`backend/app/routers/`](backend/app/routers/) |
| 애니메이션 + 움직임 줄이기 | 심사에서 새 줄이 220ms 동안 떠오름 | [`widgets/enter_in.dart`](app/lib/widgets/enter_in.dart) |
| 다크패턴 1개 + 정직한 버전 | ◎ 설정 → 다크패턴 예시 | [`features/stage/dark_pattern_scene.dart`](app/lib/features/stage/dark_pattern_scene.dart) |

### json-server 대신 FastAPI를 쓴 이유

AI 심사는 서버에서 AI를 부르고 점수를 계산해야 합니다. json-server는 저장된 JSON을 돌려주는 도구라 이 일을 혼자 할 수 없습니다. AI 키도 앱이 아니라 서버에 둬야 합니다.

| 하는 일 | 주소 |
|---|---|
| 읽기 | `GET /api/courses`, `GET /api/courses/{id}/map`, `GET /api/skills/{id}/notes` |
| 쓰기 (POST) | `POST /api/skills/{id}/notes` 노트 추가, `POST /api/skills/{id}/group` 하위 노드 묶기 |
| 고치기 (PUT) | `PUT /api/notes/{id}` 노트 수정 |

DB에 저장되어 앱을 다시 켜도 남습니다. 로컬은 SQLite, 온라인은 Postgres입니다. API 약속 전체는 [docs/api-contract.md](docs/api-contract.md), 실행 중에는 `http://127.0.0.1:8000/docs`에서 볼 수 있습니다.

---

## 4. 설계와 구현

### 시스템 구조 (3층)

```mermaid
flowchart LR
    subgraph APP["app/ (Flutter)"]
        S["화면<br/>HomeScene · SkillScene · AuditScene"] --> C["상태<br/>AppState · StageController (ChangeNotifier)"]
        C --> R["Repository<br/>SelfInfinityApi → HttpApi"]
    end
    R -- "HTTP /api" --> B
    subgraph SERVER["backend/ (FastAPI)"]
        B["routers/"] --> SV["services/ (정해진 코드)"]
        B --> AG["agents/ (AI 역할)"]
        SV --> DB[("SQLite · Postgres")]
    end
```

화면은 서버를 직접 부르지 않고 `SelfInfinityApi`를 거칩니다. 테스트와 데모에서는 이것만 `FakeApiClient`로 바꿔 끼웁니다.

### 데이터 흐름: 심사 한 번

1. **가져오기**: 노드를 열면 `GET /api/skills/{id}/overview`로 배울 내용과 기록을 읽음
2. **정리하기**: `SkillOverview` 모델로 바꿔 노드 정보 창에 4상태로 보여 줌
3. **보여 주기**: 심사를 시작하면 심사관의 첫 질문이 대화에 떠오름
4. **가공 · 쓰기**: 내 설명을 보내면 서버가 AI 판정을 3번 받아 다수결로 정하고 DB에 저장
5. **공유하기**: 통과하면 `AppState.markDataChanged()` → 홈의 나무가 금색, 왼쪽 패널 경험치가 같이 바뀜

### 화면 5개

| # | 화면 | 동작 | 하는 일 |
|---|---|---|---|
| 1 | 홈 (인생 나무) | ✅ | 코스와 노드가 나무로 자람, 다음 노드 3개 |
| 2 | 노드 | ✅ | 배울 내용, 노트, 지난 심사 기록 |
| 3 | 심사 | ✅ | 내 말로 설명, 심사관이 되물음 |
| 4 | 판정 | ✅ | 통과 / 다시, 빠진 점과 내가 한 말. 맨 아래 흐린 한 줄로 "AI가 판정하고 틀릴 수 있음" |
| 5 | 나 | ✅ | 레벨, 능력치, 오늘 할 일, 설정 |

---

## 5. 검증과 고찰

### 테스트

| 확인 | 결과 |
|---|---|
| `flutter analyze` | 문제 없음 |
| `flutter test` | 1,194 통과, 0 실패 (212개는 스크린샷 전용이라 건너뜀) |
| 서버 `pytest` | 1,467 통과, 0 실패 |
| GitHub CI | push마다 위 두 가지를 실행 ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) |
| 심사 정확도 | 50개 시나리오 × 3번 = 145/150 (96.7%). 떨어져야 할 답을 통과시킨 것 2/72 ([backend/eval/](backend/eval/)) |

화면은 휴대폰 비율(Galaxy S24, 360×780)과 큰 글씨 200%에서 넘치지 않는지 테스트로 확인합니다([`app/test/a11y_test.dart`](app/test/a11y_test.dart)).

### FutureBuilder 4상태: 노드 정보 창

노드를 누르면 열리는 정보 창의 심사 기록 부분입니다([`node_sheet.dart`](app/lib/features/map/node_sheet.dart)). 휴대폰 비율 360×780에서 찍었습니다.

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/state-loading.png" alt="로딩" width="180"><br><sub>로딩: 조용한 막대, 숫자는 아직 안 보임</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/state-error.png" alt="오류" width="180"><br><sub>오류: 안내와 다시 시도</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/state-empty.png" alt="빈" width="180"><br><sub>빈: 아직 심사 기록이 없어요</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/state-data.png" alt="데이터" width="180"><br><sub>데이터: 최고 점수, 시도, 기록</sub></td>
  </tr>
</table>

### 서버에 쓰기: POST · PUT

노드 → 먼저 배우기 → 내 노트에서 노트를 추가(POST)하고 고칩니다(PUT). 템플릿은 PATCH를 쓰지만, 우리 서버는 노트 전체를 바꾸는 PUT을 씁니다([`routers/notes.py`](backend/app/routers/notes.py)).

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/write-post-typed.png" alt="노트 입력" width="180"><br><sub>① 노트를 적고 저장</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/write-post-saved.png" alt="POST 후" width="180"><br><sub>② POST 후 목록에 추가</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/write-put-editing.png" alt="노트 고치기" width="180"><br><sub>③ 눌러서 고치기</sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/write-put-saved.png" alt="PUT 후" width="180"><br><sub>④ PUT 후 "수정됨" 표시</sub></td>
  </tr>
</table>

<details>
<summary><b>실제 FastAPI 서버에서 확인한 기록 (2026-12-10, 로컬, AI는 가짜 응답)</b></summary>

```text
# 노트 추가 (POST)
$ curl -X POST http://127.0.0.1:8765/api/skills/1/notes -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요."}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요.",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.353593Z"
}

# 노트 고치기 (PUT)
$ curl -X PUT http://127.0.0.1:8765/api/notes/1 -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)"}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.608145Z"
}

# 다시 읽기 (GET): 고친 내용이 DB에 남아 있음
$ curl http://127.0.0.1:8765/api/skills/1/notes
[
  {
    "id": 1,
    "skill_id": 1,
    "content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)",
    "created_at": "2026-12-10T06:50:08.353593Z",
    "updated_at": "2026-12-10T06:50:08.608145Z"
  }
]

# DB 파일 (SQLite) 안의 줄
$ sqlite3 evidence.db "select id, skill_id, content, created_at, updated_at from nodenote;"
1|1|b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)|2026-12-10 06:50:08.353593|2026-12-10 06:50:08.608145
```

</details>

스크린샷은 데모 데이터(`FakeApiClient`)로 찍었고, 다시 찍으려면 `SHOTS_DIR=/tmp/shots SHOTS_LANG=ko SHOTS_SCALE=2 flutter test test/screenshots_test.dart --plain-name "course evidence"`를 실행합니다(`SHOTS_LANG`을 `en`·`zh`로 바꾸면 그 언어로 찍힘).

### 실기기

- **기기**: Samsung Galaxy S24 (SM-S9210, Android 17), Release APK (`com.yonsei.gai3008.selfinfinity`), 배포 서버(FastAPI + Supabase) 연결 (2026-12-23)
- **발표 영상 · 30초 실기기 데모**: https://youtu.be/IqW8YbjVENw (05:47, 29.8초 Galaxy S24 실기기 데모 포함, 부분 공개)

<img src="docs/install.jpg" alt="Galaxy S24 실기기 설치 사진" width="520">

### 사용자 리뷰

| 사용자 | 한 말 | 반영 / 보류 / 안 함 |
|---|---|---|
| 사용자 A (시험 전날 벼락치기 대학생 · 모바일 첫 사용) | “'처음 배운 적이 없다, 작은 것부터 말하라'고 되물어서 객관식보다 모르는 부분이 잘 드러났다. 다만 심사 중 남은 질문 수가 안 보이고, 초기 설정에서 대가·승리조건·정체성·메인 퀘스트를 다 물은 뒤에야 코스를 만들게 되어 바로 한 단원 시험 보기 어렵다.” | **보류**: ① `n번째 질문 / 최대 N번` 표시(1순위), ② 코스 만들기를 설정 첫 단계로 이동(3순위) |
| 사용자 B (꼼꼼한 이공계 학생 · 불합격 후 이의 제기) | “상세 화면에서 빠진 점과 내 원문을 나란히 보여 주는 건 좋다. 다만 '저는 그렇게 말하지 않았어요'가 `⋯` 메뉴에 숨어 있고 눌러도 즉시 재판정이 안 되며, 95점인데 별 2개인 이유(심사 길이 기준) 설명과 수식 입력이 아쉽다. 'AI가 틀릴 수 있다'는 안내도 필요하다.” | **일부 반영 (`7774d97`) · 보류**: 판정 카드 하단 "AI가 질문하고 판정해요. 틀릴 수 있어요" 안내 반영. 즉시 재판정(2순위)·별점 설명·수식 입력은 보류 |
| 사용자 C (2주간 매일 15분 독학 직장인) | “교훈 카드가 다음 심사에 다시 나와 '지킴'·'다시 발생'을 보여 주는 게 좋다. 다만 1·3·7·14·30일 복습 주기가 있는데 푸시 알림이 없어 앱을 열지 않으면 모르고, 노드가 많아지면 별자리 지도보다 '개요'만 쓰게 된다.” | **보류**: 매일 복습 알림과 딥링크 진입(4순위, 알림 권한 필요). 노드 과밀은 제자리 묶기(`850e610`)와 개요 탭으로 우선 대응 |

개선 우선순위: ① 질문 진행 표시 → ② 이의 제기 즉시 재판정 → ③ 코스 만들기 첫 단계 이동 → ④ 복습 푸시 알림.

### 애니메이션: 왜 움직이나

심사에서 새로 온 말 한 줄만 220ms 동안 떠오릅니다. 긴 대화에서 방금 온 말이 어디인지 알려 주기 위해서입니다. 휴대폰의 '애니메이션 삭제'(iOS는 '동작 줄이기')를 켜면 움직이지 않고 바로 나타납니다.

### 다크패턴: 미리 체크된 선택

◎ 설정 → **다크패턴 예시**에서만 보입니다. 실제 화면 흐름에는 나오지 않고, 고른 값은 저장하거나 보내지 않습니다.

| | 다크패턴 예시 | 정직한 버전 |
|---|---|---|
| 처음 상태 | 이미 체크됨 | 비어 있음 |
| 글씨 | 작고 흐림 | 본문과 같은 크기 |
| 알려 주는 것 | "서비스 개선 및 제휴사 제공" | 무엇을, 언제까지, 끄는 법 |
| 결과 | '계속'만 눌러도 동의한 셈 | 직접 체크한 사람만 동의 |

사용자는 보통 체크 상자를 읽지 않고 큰 버튼만 누릅니다. 그래서 처음부터 체크해 두고 글씨를 작게 하면, 모르는 사이에 내 설명을 남에게 넘기는 데 동의하게 됩니다. 정직한 버전은 기본값을 비워 두고, 무엇을 얼마나 쓰는지를 같은 크기로 보여 줍니다.

<img src="docs/screenshots/dark-pattern.png" alt="다크패턴 예시와 정직한 버전" width="240">

### 알려진 한계

- 하위 노드 묶기는 되돌릴 수 없습니다. 묶은 그룹을 지우면 안의 노드도 함께 지워집니다.
- 큰 글씨 200%에서는 나무 확대 버튼이 숨습니다. 두 손가락으로 확대하거나 목록 보기를 씁니다.
- 계정 삭제 기능이 없습니다. 지금은 로그아웃만 됩니다.

---

## 6. 실행 방법

준비물: Flutter 3.47 이상, Python 3.12 이상.

```bash
# 한 번에 (서버 + 웹 앱). AI 키가 없어도 가짜 응답으로 돌아가서 비용이 들지 않음
./run.sh                     # → http://127.0.0.1:8090

# 서버만
cd backend
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
LLM_PROVIDER=mock .venv/bin/uvicorn app.main:app --port 8000

# 앱만
cd app && flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

| 실행 대상 | 서버 주소 | 바꾸는 법 |
|---|---|---|
| Chrome · macOS · iOS 시뮬레이터 | `http://127.0.0.1:8000/api` | `--dart-define=API_BASE_URL=...` |
| Android 에뮬레이터 | `http://10.0.2.2:8000/api` | `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api` |
| 실기기 (배포된 서버) | 배포 주소 | `scripts/build_phone.sh` ([docs/w13-device.md](docs/w13-device.md)) |
| 서버 없이 (데모) | 없음 | `--dart-define=USE_FAKE_API=true` |

커밋 전 확인:

```bash
cd app && flutter analyze && flutter test
cd backend && .venv/bin/python -m pytest -q
```

---

## 7. 참고 자료와 AI 사용 기록

### 참고 자료

- Flutter 공식 문서 https://docs.flutter.dev · provider https://pub.dev/packages/provider · FastAPI https://fastapi.tiangolo.com
- 기말 가이드 https://gai3008-final-a6099841.miri.dev · 시작 템플릿 https://github.com/hongsw/gai3008-final-starter
- 이 저장소의 설계 문서: [WHITEPAPER](docs/WHITEPAPER.md), [DESIGN](docs/DESIGN.md), [api-contract](docs/api-contract.md)

### AI 사용 기록

AI 도구가 따르는 규칙은 [AGENTS.md](AGENTS.md)에 있습니다. 2026-12-10부터 모든 커밋 마지막 줄에 `AI: 도구 / 받아들임 / 고침 / 버림`을 적습니다. 그 전 커밋에는 이 줄이 없고, 기록을 고치는 명령(`--amend`, `rebase`, `push --force`)은 쓰지 않기로 해서 그대로 두었습니다. 대신 [docs/progress.md](docs/progress.md)에 커밋마다 한 줄로 옮겨 적었습니다.

| 도구 | 받아들임 | 고침 | 버림 |
|---|---|---|---|
| Claude Code | 하위 노드가 너무 많은 노드를 지우지 않고 그 자리에서 묶는 방법 | 다크패턴 결과를 토스트로 보이던 것을 카드 안 글로 (휴대폰에서 토스트가 버튼을 가림) | LLM 노드를 통째로 지우는 방법 (하위 노드 24개와 기록이 사라짐) |
| Claude Code | 휴대폰 비율 360×780으로 모든 화면 다시 확인 | 한국어가 단어 중간에서 줄이 바뀌던 것 | 넓은 화면 기준 스크린샷 |

자세한 기록과 메뉴 선택 이유는 [docs/menu.md](docs/menu.md), [docs/progress.md](docs/progress.md)에 있습니다.

---

개발: 개인 프로젝트 (과제 규칙에 따라 실명은 적지 않음)
