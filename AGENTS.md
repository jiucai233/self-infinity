# AGENTS.md — AI와 함께 일하는 규칙

AI 도구(Claude Code 등)는 아래 규칙을 따른다. 사람(저장소 주인)이 직접 지시하면 그 지시가 우선한다.

## 앱
- 배운 것을 자기 말로 설명하면 AI 심사관이 판정하는 공부 앱. 화면 흐름은 docs/goal.md.
- 앱은 `app/` (Flutter), 서버는 `backend/` (FastAPI). API 약속은 `docs/api-contract.md`.
- 서버는 json-server가 아니라 직접 만든 FastAPI를 쓴다. Firebase 등 다른 백엔드를 넣지 않는다.

## 지킬 것
1. 화면은 서버를 직접 부르지 않는다. `SelfInfinityApi`를 거친다.
2. AI 키는 서버에만 둔다. `.env`는 읽어서 보여 주거나 커밋하지 않는다.
3. 화면 문구는 영어·한국어·중국어 세 파일(`app/lib/l10n/*.arb`)에 함께 넣는다.
4. 화면을 바꾸면 휴대폰 비율(360×780)로 먼저 본다.
5. 휴대폰 설정 '움직임 줄이기'를 켜면 움직임을 멈춘다. 움직임에는 "왜 움직이나"를 주석 한 줄로 남긴다. 터치 영역은 48px 이상.
6. 심사 결과, 사용자 의견, 테스트 결과를 지어내지 않는다.
7. 화면은 요소를 줄이는 쪽으로 고친다.
8. 다크패턴은 `features/stage/dark_pattern_scene.dart` 1개만. "다크패턴 예시" 표시와 정직한 버전을 함께 두고, 실제 저장·전송은 없다.
9. 실명·학번·연락처를 코드, 문서, 커밋 메시지에 넣지 않는다. 사용자는 "사용자 A"처럼 적는다.

## 커밋 전 확인
```bash
cd app && flutter analyze && flutter test
cd backend && .venv/bin/python -m pytest -q
```
모두 통과해야 커밋한다. 커밋할 때마다 `docs/progress.md`에 한 줄을 더한다.

## 커밋 메시지
- 첫 줄: 무엇이 바뀌었는지 한 줄.
- 마지막 줄은 AI 기록 (2026-12-10부터 모든 커밋):
  ```
  AI: 도구 / 받아들임 / 고침 / 버림
  ```
  예: `AI: Claude Code / 묶기 방식 받아들임 / 토스트를 카드 안 글로 고침 / 노드 통째로 지우기는 버림`
- AI를 쓰지 않았으면 `AI: 사용 안 함`.

## 하지 않는 것 (기록을 지우거나 고치는 명령)
- `git push --force` / `git push -f`, `git rebase`, `git reset --hard`, `git commit --amend`
- 실수했으면 새 커밋으로 되돌린다 (`git revert` 또는 고친 커밋 추가).
