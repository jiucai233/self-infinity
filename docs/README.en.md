# Self-Infinity

Final project for GAI3008-01. The sections follow the seven in the [submission README template](https://github.com/hongsw/gai3008-final-starter/blob/main/docs/guide/submission-checklist.md).

Languages: [한국어](../README.md) · **English** · [中文](README.zh.md). The longer technical overview is [overview.en.md](overview.en.md).

Contents: [1. The app](#1-the-app) · [2. Problem and goal](#2-problem-and-goal) · [3. Technology](#3-technology) · [4. Design and implementation](#4-design-and-implementation) · [5. Verification and reflection](#5-verification-and-reflection) · [6. How to run](#6-how-to-run) · [7. References and AI use](#7-references-and-ai-use)

---

## 1. The app

**Self-Infinity: a study app you pass only by explaining in your own words**

Write one line about what you want to learn and a course is built and hung on your life tree as nodes. To clear a node, you explain it to an AI auditor in your own words. The auditor asks back like someone learning it for the first time, and where you get stuck is what you don't know yet. A pass turns the node gold and raises your XP. A fail shows what was missing next to what you said, and your reflection becomes a lesson card that comes back in the next audit.

<table>
  <tr>
    <td align="center" width="33%"><img src="screenshots/en/home.png" alt="Life tree" width="200"><br><sub>Home: the life tree</sub></td>
    <td align="center" width="33%"><img src="screenshots/en/audit.png" alt="Audit" width="200"><br><sub>Audit: explain it in your own words</sub></td>
    <td align="center" width="33%"><img src="screenshots/en/passed.png" alt="Passed" width="200"><br><sub>Verdict: passed</sub></td>
  </tr>
</table>

---

## 2. Problem and goal

- **Who**: university students preparing for exams alone with lecture videos and AI summaries
- **When**: the night before the exam, having read everything, they try to explain it to a friend and get stuck
- **Evidence**: “She asked me to start small as if she had never learned it before, which exposed what I didn't know better than multiple choice.” — User A (student cramming the night before an exam)
- **Goal**: right after studying, let them check by explaining out loud whether they really understood
- **How we judge it**: in the device test, 4 of 5 people finish one audit without help and name one place they got stuck

The full plan is in [goal.md](goal.md) (Korean).

---

## 3. Technology

| Technology | Where | File |
|---|---|---|
| Future · async/await | Loading courses, sending an explanation and waiting for the verdict | [`app/lib/api/http_api.dart`](../app/lib/api/http_api.dart) |
| StatelessWidget · StatefulWidget | The error view has nothing that changes, so it is Stateless; the audit screen grows a conversation, so it is Stateful | [`widgets/error_view.dart`](../app/lib/widgets/error_view.dart), [`features/audit/audit_scene.dart`](../app/lib/features/audit/audit_scene.dart) |
| Form · TextFormField validation | Sign-in (email format, password), setting a password, node names. A wrong value shows the reason under its field and the server is not called | [`features/auth/sign_in_scene.dart`](../app/lib/features/auth/sign_in_scene.dart), [`set_password_scene.dart`](../app/lib/features/auth/set_password_scene.dart), [`skill/edit_node.dart`](../app/lib/features/skill/edit_node.dart) |
| FutureBuilder, 4 states | Node info sheet: loading · error · empty · data | [`features/map/node_sheet.dart`](../app/lib/features/map/node_sheet.dart) |
| Provider (ChangeNotifier) | `AppState`: when an audit ends, the life tree on Home and the left panel (XP) both read again | [`app/lib/app/app_state.dart`](../app/lib/app/app_state.dart), [`app/providers.dart`](../app/lib/app/providers.dart) |
| Server reads and writes | **Our own FastAPI server instead of json-server** (below) | [`backend/app/routers/`](../backend/app/routers/) |
| Animation + reduce motion | In an audit, a new line rises in over 220 ms | [`widgets/enter_in.dart`](../app/lib/widgets/enter_in.dart) |
| One dark pattern + an honest version | ◎ settings → Dark pattern example | [`features/stage/dark_pattern_scene.dart`](../app/lib/features/stage/dark_pattern_scene.dart) |

### Why FastAPI instead of json-server

An AI audit has to call the AI and compute a score on the server. json-server returns stored JSON, so it cannot do this on its own. The AI key also has to live on the server, not in the app.

| What | Endpoint |
|---|---|
| Read | `GET /api/courses`, `GET /api/courses/{id}/map`, `GET /api/skills/{id}/notes` |
| Write (POST) | `POST /api/skills/{id}/notes` add a note, `POST /api/skills/{id}/group` group child nodes |
| Update (PUT) | `PUT /api/notes/{id}` edit a note |

Data is saved in a database and survives restarting the app: SQLite locally, Postgres online. The full API contract is [api-contract.md](api-contract.md); while the server runs it is also at `http://127.0.0.1:8000/docs`.

---

## 4. Design and implementation

### System structure (3 layers)

```mermaid
flowchart LR
    subgraph APP["app/ (Flutter)"]
        S["Screens<br/>HomeScene · SkillScene · AuditScene"] --> C["State<br/>AppState · StageController (ChangeNotifier)"]
        C --> R["Repository<br/>SelfInfinityApi → HttpApi"]
    end
    R -- "HTTP /api" --> B
    subgraph SERVER["backend/ (FastAPI)"]
        B["routers/"] --> SV["services/ (fixed code)"]
        B --> AG["agents/ (AI roles)"]
        SV --> DB[("SQLite · Postgres")]
    end
```

Screens never call the server directly; they go through `SelfInfinityApi`. Tests and the demo swap only that for `FakeApiClient`.

### Data flow: one audit

1. **Fetch**: opening a node reads what to learn and the history with `GET /api/skills/{id}/overview`
2. **Shape**: it becomes a `SkillOverview` model, shown in the node sheet in 4 states
3. **Show**: starting an audit brings the auditor's first question into the conversation
4. **Process and write**: sending an explanation makes the server ask the AI for a verdict 3 times, take the majority and save it
5. **Share**: on a pass, `AppState.markDataChanged()` → the tree on Home turns gold and the XP in the left panel changes with it

### Five screens

| # | Screen | Works | What it does |
|---|---|---|---|
| 1 | Home (life tree) | ✅ | Courses and nodes grow as a tree, with the next 3 nodes |
| 2 | Node | ✅ | What to learn, notes, past audits |
| 3 | Audit | ✅ | Explain in your own words, the auditor asks back |
| 4 | Verdict | ✅ | Pass / again, what was missing next to what you said. One faint line at the bottom says an AI judged and can be wrong |
| 5 | Me | ✅ | Level, stats, today's tasks, settings |

---

## 5. Verification and reflection

### Tests

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 1,194 passed, 0 failed (212 skipped: screenshot-only) |
| Server `pytest` | 1,467 passed, 0 failed |
| GitHub CI | Runs both of the above on every push ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) |
| Audit accuracy | 50 scenarios × 3 runs = 145/150 (96.7%). Answers that should fail but passed: 2/72 ([backend/eval/](../backend/eval/)) |

Tests check that screens don't overflow at phone ratio (Galaxy S24, 360×780) and at 200% text ([`app/test/a11y_test.dart`](../app/test/a11y_test.dart)).

### FutureBuilder, 4 states: the node sheet

The audit history part of the sheet that opens when you tap a node ([`node_sheet.dart`](../app/lib/features/map/node_sheet.dart)), taken at phone ratio 360×780.

<table>
  <tr>
    <td align="center" width="25%"><img src="screenshots/en/state-loading.png" alt="Loading" width="180"><br><sub>Loading: a quiet bar, no numbers yet</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/state-error.png" alt="Error" width="180"><br><sub>Error: a message and Try again</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/state-empty.png" alt="Empty" width="180"><br><sub>Empty: No audits yet</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/state-data.png" alt="Data" width="180"><br><sub>Data: best score, attempts, history</sub></td>
  </tr>
</table>

### Writing to the server: POST · PUT

Node → Learn first → My notes: add a note (POST), then edit it (PUT). The template uses PATCH; our server uses PUT, which replaces the whole note ([`routers/notes.py`](../backend/app/routers/notes.py)).

<table>
  <tr>
    <td align="center" width="25%"><img src="screenshots/en/write-post-typed.png" alt="Typing a note" width="180"><br><sub>① Write a note and save</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/write-post-saved.png" alt="After POST" width="180"><br><sub>② Added to the list after POST</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/write-put-editing.png" alt="Editing a note" width="180"><br><sub>③ Tap it to edit</sub></td>
    <td align="center" width="25%"><img src="screenshots/en/write-put-saved.png" alt="After PUT" width="180"><br><sub>④ Marked "edited" after PUT</sub></td>
  </tr>
</table>

<details>
<summary><b>Record from the real FastAPI server (2026-12-10, local, AI replies mocked). The run used a Korean note and is shown as captured.</b></summary>

```text
# Add a note (POST)
$ curl -X POST http://127.0.0.1:8765/api/skills/1/notes -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요."}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요.",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.353593Z"
}

# Edit the note (PUT)
$ curl -X PUT http://127.0.0.1:8765/api/notes/1 -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)"}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.608145Z"
}

# Read it back (GET): the edit is still in the database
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

# The row in the database file (SQLite)
$ sqlite3 evidence.db "select id, skill_id, content, created_at, updated_at from nodenote;"
1|1|b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)|2026-12-10 06:50:08.353593|2026-12-10 06:50:08.608145
```

</details>

The screenshots use demo data (`FakeApiClient`). To take them again: `SHOTS_DIR=/tmp/shots SHOTS_LANG=en SHOTS_SCALE=2 flutter test test/screenshots_test.dart --plain-name "course evidence"` (`ko` or `zh` for the other languages).

### Device

- **Device**: Samsung Galaxy S24 (SM-S9210, Android 17), Release APK (`com.yonsei.gai3008.selfinfinity`), connected to the deployed FastAPI + Supabase backend (2026-12-23)
- **30-second demo video**: recorded on device and trimmed to 29.8s (included in the presentation video; YouTube link to be added after upload)

<img src="../install.jpg" alt="Galaxy S24 install screenshot" width="520">

### User reviews

| User | What they said | Done / later / not doing |
|---|---|---|
| User A (exam-night crammer · first mobile use) | “Asking me to start small as if she had never learned it exposed my gaps better than multiple choice. Still, I can't see how many questions are left during an audit, and setup asks for cost, win condition, identity and main quest before letting me create a course.” | **Later**: (1) show `question k / max N` counter (priority 1), (2) move course creation to the first step of setup (priority 3) |
| User B (detail-oriented STEM student · after a fail) | “The replay putting each gap next to my own words is great. But 'I didn't say that' is hidden in the `⋯` menu and doesn't re-judge right away, 95 points gave 2 stars without explaining it tracks audit length, and typing formulas on a phone is painful. It also needs a note that AI can be wrong.” | **Partly done (`7774d97`) · Later**: added the quiet 3-language AI disclaimer at the bottom of the verdict card. Re-judging on dispute (priority 2), star-length hint and formula input are deferred |
| User C (self-learner · 15 min/day for 2 weeks) | “I like that lesson cards return in the next audit showing 'held' or 'happened again'. But the 1/3/7/14/30-day review schedule has no push notifications so I forget unless I open the app, and with many nodes I end up using Outline instead of the star map.” | **Later**: daily review notifications and deep-link entry (priority 4, requires notification permission). Dense trees stay handled by group-in-place (`850e610`) and Outline |

Improvement priority: (1) question progress counter → (2) immediate re-judge on dispute → (3) move course creation to step 1 of setup → (4) daily review push notifications.

### Animation: why it moves

In an audit, only the newly arrived line rises in over 220 ms. In a long conversation it shows where the latest line is. With the phone's "Remove animations" (iOS: "Reduce Motion") on, it appears at once without moving.

### Dark pattern: a pre-checked choice

It appears only under ◎ settings → **Dark pattern example**. It is not in the real screen flow, and the choice is neither saved nor sent.

| | Dark pattern example | Honest version |
|---|---|---|
| Starts | Already checked | Empty |
| Text | Small and faint | Same size as body text |
| What it tells you | "to improve the service and provided to partners" | What, for how long, how to turn it off |
| Result | Pressing Continue alone counts as agreeing | Only people who check it agree |

People usually don't read checkboxes; they press the big button. So a box that starts checked, in small text, gets them to agree to hand their explanations to others without knowing. The honest version leaves the default empty and says what is used and for how long at the same size.

<img src="screenshots/en/dark-pattern.png" alt="Dark pattern example and honest version" width="240">

### Known limits

- Grouping child nodes cannot be undone. Deleting a group also deletes the nodes inside it.
- At 200% text the tree's zoom buttons hide. Pinch to zoom or use the outline view.
- There is no account deletion yet. Only sign-out.

---

## 6. How to run

You need Flutter 3.47+ and Python 3.12+.

```bash
# All at once (server + web app). Without an AI key it runs on mock replies, at no cost
./run.sh                     # → http://127.0.0.1:8090

# Server only
cd backend
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
LLM_PROVIDER=mock .venv/bin/uvicorn app.main:app --port 8000

# App only
cd app && flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

| Target | Server address | How to change |
|---|---|---|
| Chrome · macOS · iOS simulator | `http://127.0.0.1:8000/api` | `--dart-define=API_BASE_URL=...` |
| Android emulator | `http://10.0.2.2:8000/api` | `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api` |
| Real device (deployed server) | the deployed address | `scripts/build_phone.sh` ([w13-device.md](w13-device.md)) |
| No server (demo) | none | `--dart-define=USE_FAKE_API=true` |

Before committing:

```bash
cd app && flutter analyze && flutter test
cd backend && .venv/bin/python -m pytest -q
```

---

## 7. References and AI use

### References

- Flutter docs https://docs.flutter.dev · provider https://pub.dev/packages/provider · FastAPI https://fastapi.tiangolo.com
- Final guide https://gai3008-final-a6099841.miri.dev · starter template https://github.com/hongsw/gai3008-final-starter
- Design documents in this repository: [WHITEPAPER](WHITEPAPER.md), [DESIGN](DESIGN.md), [api-contract](api-contract.md)

### AI use

The rules AI tools follow are in [AGENTS.md](../AGENTS.md). From 2026-12-10, the last line of every commit is `AI: tool / accepted / fixed / dropped` (written in Korean, as the course asks). Earlier commits don't have this line; we agreed not to use commands that rewrite history (`--amend`, `rebase`, `push --force`), so they stay as they are. Instead, [progress.md](progress.md) records one line per commit.

| Tool | Accepted | Fixed | Dropped |
|---|---|---|---|
| Claude Code | Grouping a node's too many children in place instead of deleting them | The dark pattern result, shown as a toast, became text inside the card (on a phone the toast covered the button) | Deleting the LLM node outright (its 24 children and their history would be gone) |
| Claude Code | Checking every screen again at phone ratio 360×780 | Korean lines breaking in the middle of a word | Screenshots based on a wide screen |

The detailed record and why each menu item was chosen are in [menu.md](menu.md) and [progress.md](progress.md) (Korean).

---

Author: Individual project (no real names, per the course rules)
