# 페이지의 문장과 코드 위치

- 읽은 코드: main 커밋 44413c5 (worktree `wt/store`). 경로는 모두 이 저장소 기준이에요.
- `[w13]` = 브랜치 `w13-device`의 파일이에요. `[pub]` = `~/.pub-cache/hosted/pub.dev/` 안의 패키지 코드예요.
- `.env`는 열지 않았어요. 그래서 실제 서버 설정(어느 AI 회사를 쓰는지)은 문서로만 확인했어요.

## A. 스토어 페이지

| 문장 | 위치 |
|---|---|
| 배우고 싶은 것을 한 줄로 적는다 | app/lib/features/chat/home_scene.dart, 입력창 글 "배우고 싶은 건…" (스크린샷 3, 4) |
| PDF·TXT·MD, 4MB까지 | app/lib/upload/file_picker_service.dart:18, :21 / backend/app/services/uploads.py:17-19 |
| 말로 답하기 | app/lib/voice/platform_voice_service.dart:77-89 |
| 처음 배우는 사람처럼 되묻는다 | 스크린샷 2, 첫 질문 "저는 한 번도 배운 적이 없어요" / 듣는 사람은 expert, student, child 중 하나 backend/app/services/audit_style.py:37 |
| 분명해지거나 정한 질문 수에 닿으면 판정 | backend/app/agents/auditor.py:600-603 / 기본 8번, 과제 4번 backend/app/config.py:76, :85 / backend/app/services/audit_flow.py:237 |
| 통과한 노드는 금색 | app/lib/theme/tokens.dart:181-184 / app/lib/features/map/graph_view.dart:456 |
| XP는 통과했을 때만 | backend/app/services/audit_flow.py:620-634 (RewardEvent는 passed 안에서만 만들어짐) / 합계 backend/app/services/profile.py:140-141 |
| 빠진 점을 내가 한 말과 나란히 | backend/app/models.py:227-229, 269-277 |
| 교훈 카드를 다음 심사에 다시 꺼낸다(최대 3개) | backend/app/agents/recorder.py:76-86 / backend/app/agents/memory_retriever.py:16-36 |
| 계정 없이 체험하기 | app/lib/l10n/app_ko.arb:14 / app/lib/app/app.dart:149-161, 180 |
| 한국어, 영어, 중국어 | app/lib/l10n/app_localizations.dart:95 |
| 판정 기본 3번, 다수결 | backend/app/config.py:78 / backend/app/services/audit_flow.py:495-544 |
| 통과는 반론 AI가 한 번 더 확인 | backend/app/config.py:87 / backend/app/services/audit_flow.py:409-418 |
| '저는 그렇게 말하지 않았어요'는 기록만, 판정은 그대로 | app/lib/l10n/app_ko.arb:590-592 / backend/app/routers/audits.py:119-137 / backend/app/services/learner.py:50-53 |
| 전송에 실패해도 답이 남는다 | app/lib/features/audit/audit_scene.dart:400-408 |
| 코스를 기록까지 지운다(칸을 체크했을 때) | app/lib/features/map/delete_course.dart:24 / backend/app/services/courses.py:81-133 |
| 50개 × 3번, 145/150, 2/72, 3/78, 139/150 | backend/eval/README.md:290-320 (표 :307, 고치기 전 :320) |
| 앱 테스트 1,178 통과, 205 건너뜀 | main de22aac에서 flutter test (2026-12-04 실행) |
| 서버 테스트 1,467 통과 | main de22aac에서 pytest (2026-12-04 실행) |
| 버전 1.0.0 | [w13] app/pubspec.yaml:4 = 1.0.0+1. main은 app/pubspec.yaml:4 = 0.1.0+1 |
| 카테고리 교육, 만 14세 이상 | 코드에 없음. 이 페이지의 제안 |

## B. 개인정보: 모으는 정보

| 정보 | 저장 | AI로 보냄 | 지우기 |
|---|---|---|---|
| 이메일, 로그인 | Supabase로 바로 app/lib/auth/supabase_auth.dart:80-82, 95-102 / 서버는 토큰만 확인 backend/app/auth.py:45-68 | 이메일 쓰는 곳은 backend/app/routers/profile.py:28, routers/dev.py:18-22 뿐 | 없음. 앱은 로그아웃만 app/lib/auth/supabase_auth.dart:148 |
| 코스, 노드 | backend/app/models.py:132, 151 | backend/app/agents/planner.py | backend/app/routers/courses.py:59-70, routers/skills.py:213 |
| 심사 답과 판정 | backend/app/models.py:203, 280-289 | backend/app/llm/openai_compatible.py:64-85 | backend/app/services/courses.py:88-133, services/course_edit.py:128 |
| 반성, 교훈 카드 | backend/app/models.py:292-299 | backend/app/agents/recorder.py:76-86 | backend/app/services/courses.py:124 (코스나 노드와 함께) |
| 홈 대화 | backend/app/models.py:465 | backend/app/services/chat.py:384-398, 456-481 | 없음 (backend/app/routers/chat.py에 POST, GET만) |
| 올린 파일의 글자 | backend/app/models.py:478-484 / 글자만, 10만 자까지 backend/app/services/uploads.py:3, 18, 70-81 | 앞 2만 자 backend/app/agents/planner.py:75, 421 / 코스 보완 backend/app/routers/courses.py:74-98 | 없음 (routers/uploads.py에 POST만) |
| 생활 기록 | backend/app/models.py:394-409 (원문 :403, 몸무게 :409) | backend/app/agents/checkin_converter.py:108-115 / backend/app/agents/guide.py:146-159 | 숫자만 backend/app/services/checkin.py:142-157, schemas.py:454-457 |
| 이어지는 상황 | backend/app/models.py:422-434 | backend/app/services/facts.py:10-12 | backend/app/routers/life.py:82, services/facts.py:219-228 |
| 노트 | backend/app/models.py:540-547 | 보내지 않음 :541 | backend/app/routers/notes.py:70 |
| 목표, 되고 싶은 모습 | backend/app/models.py:487-515, 527 | backend/app/agents/course_scout.py:66-99 | backend/app/routers/goals.py:28 |
| 일지 | backend/app/models.py:518 | 대화로도 저장 backend/app/services/chat.py:681-690 | 없음 |
| 사용량 | backend/app/models.py:550, 577 | 해당 없음 | 없음 |

- 생활 조언 AI는 평균, 상황, 프로필만 받아요: backend/app/services/life.py:176-212, backend/app/agents/life_coach.py:4-7.
- 계정마다 저장 공간을 나눠요: backend/app/auth.py:29-34, backend/app/db.py:45-52.
- 광고·분석 도구 없음: app/pubspec.yaml(dependencies), backend/requirements.txt에 해당 패키지가 없어요.

## C. 어디로 가나

| 곳 | 위치 |
|---|---|
| OpenAI 주소 HTTPS | backend/app/llm/openai.py:7, llm/decisions.py:18, services/course_match.py:36 |
| Claude, DeepSeek, Kimi | backend/app/llm/claude.py:20, deepseek.py:16, kimi.py:8 |
| 회사를 고르는 규칙 | backend/app/llm/__init__.py:12-21, 50-80 / 두 번째 심사 모델 :83-92 |
| 분류와 제목 비교는 항상 OpenAI | backend/app/llm/decisions.py:18-19, 44-55 / backend/app/services/course_match.py:36-37, 57-66 |
| 배포 서버는 OpenAI | docs/deploy.md:60 (문서 기준) |
| Tavily 검색, 검색어가 로그에 남음 | backend/app/search/tavily.py:18, 33, 39 |
| Google 로그인 | app/lib/auth/supabase_auth.dart:132-137 |
| 휴대폰 음성: 서버로 소리를 안 보냄 | app/lib/voice/audio_io_stub.dart:5-13, live_io_stub.dart:3-10, app/lib/app/app.dart:126, 128 |
| 휴대폰 음성: 기기 안에서만 처리하도록 정하지 않음 | app/lib/voice/platform_voice_service.dart:77-89 (onDevice 없음) |
| 웹 음성: 서버를 거쳐 OpenAI, 저장 안 함 | backend/app/services/voice.py:21-22, 98-126 (로그는 크기만 :125) |
| 웹 음성: OpenAI로 바로 | backend/app/services/realtime.py:40-41, 303-316, 371-393 (사용자 번호는 해시 :367-368) |

## D. 휴대폰에 남는 것, 전송

- 언어: app/lib/l10n/app_language.dart:41, 58-60, 78-79.
- 로그인 상태: [pub] supabase_flutter-2.18.0/lib/src/local_storage.dart:67-115, app/lib/main.dart:20-22.
- 기본 서버 주소는 http 로컬: app/lib/api/http_api.dart:52. 배포는 https: docs/deploy.md 5장, [w13] scripts/build_phone.sh, docs/w13-device.md.
- [w13] app/android/app/src/main/AndroidManifest.xml:6 `usesCleartextTraffic="true"` (HTTP 허용).
- 저장할 때의 암호화: 앱 코드에는 없음 (backend/app/models.py의 일반 칸). 데이터베이스 회사의 설정은 확인하지 못함.

## E. 권한

- 있는 권한: app/android/app/src/main/AndroidManifest.xml:2 RECORD_AUDIO, :3 INTERNET. 위치, 카메라, 연락처, 알림, 저장소 권한은 없어요.
- iOS: app/ios/Runner/Info.plist의 NSMicrophoneUsageDescription, NSSpeechRecognitionUsageDescription.
- 파일: 시스템 선택 창, 한 개만. app/lib/upload/file_picker_service.dart:35-42.
- 안 맞는 것: BLUETOOTH_CONNECT. [pub] speech_to_text-7.5.0/android/src/main/kotlin/com/csdcorp/speech_to_text/SpeechToTextPlugin.kt:499-511이 실행 중에 요청하는데, 매니페스트에 없고 앱이 끄는 옵션도 안 써요(app/lib/voice/platform_voice_service.dart:27-34).

## F. 없는 것 (찾아봤지만 코드에 없음)

- 계정 삭제 API, 보관 기간에 맞춰 지우는 작업: 보관 기간은 **정해지지 않음**.
- 나이 확인, 동의, 개인정보 링크: app/lib/auth/auth_service.dart:84-94는 이메일과 비밀번호만 검사해요.
- 백업 설정: AndroidManifest.xml에 allowBackup이 없음(Android 기본값은 켜짐).

## G. 고칠 점

1. (고침, main) 앱 아이콘: 기본 Flutter 로고를 이 페이지의 별자리 나무 아이콘으로 바꿨어요. Android(적응형 포함), iOS, Web 모두 scripts/make_icons.py로 그려요.
2. "나만 볼 수 있어요" app/lib/l10n/app_ko.arb:596, "하루하루의 기록은 받지 않아요" :445. 앞은 우리 데이터베이스에 저장되고, 뒤는 조언에만 맞는 말이에요.
3. (고침, main de22aac) 빈 홈: 안내 글이 확대 버튼과 겹치던 것.
4. (고침, main 1f10437) 글자 200%: 아래 탭 줄이 2px 넘치던 것.
5. 앱 안의 긴 한국어 답이 낱말 중간에서 줄이 바뀌어요("함수예/요", 스크린샷 2).
6. (고침, main) 앱 안의 AI 안내: 판정 카드 맨 아래에 흐린 한 줄 "AI가 질문하고 판정해요. 틀릴 수 있으니 중요한 내용은 다시 확인하세요." app/lib/features/audit/verdict_card.dart, app/lib/l10n/app_*.arb의 aiVerdictNotice.
