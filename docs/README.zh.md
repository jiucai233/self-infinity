# Self-Infinity

GAI3008-01 期末项目。目录按[提交用 README 模板](https://github.com/hongsw/gai3008-final-starter/blob/main/docs/guide/submission-checklist.md)的 7 节来写。

语言：[한국어](../README.md) · [English](README.en.md) · **中文**。更长的英文技术介绍在 [overview.en.md](overview.en.md)。

目录：[1. 应用介绍](#1-应用介绍) · [2. 问题与目的](#2-问题与目的) · [3. 使用的技术](#3-使用的技术) · [4. 设计与实现](#4-设计与实现) · [5. 验证与思考](#5-验证与思考) · [6. 运行方法](#6-运行方法) · [7. 参考资料与 AI 使用记录](#7-参考资料与-ai-使用记录)

---

## 1. 应用介绍

**Self-Infinity：用自己的话讲清楚才能通关的学习应用**

写一句想学什么，就会生成一门课程，以节点的形式挂在人生树上。要通关一个节点，得用自己的话讲给 AI 审核官听。审核官像第一次学的人一样追问，你卡住的地方就是你还没懂的地方。通过后节点变成金色，经验值上涨。没通过时，会把漏掉的点放在你说过的话旁边，你写的反思会变成教训卡，在下一次审核时再出现。

<table>
  <tr>
    <td align="center" width="33%"><img src="screenshots/zh/home.png" alt="人生树" width="200"><br><sub>首页：人生树</sub></td>
    <td align="center" width="33%"><img src="screenshots/zh/audit.png" alt="审核" width="200"><br><sub>审核：用自己的话讲</sub></td>
    <td align="center" width="33%"><img src="screenshots/zh/passed.png" alt="通关" width="200"><br><sub>判定：通关</sub></td>
  </tr>
</table>

---

## 2. 问题与目的

- **谁**：靠课程视频和 AI 总结独自备考的大学生
- **什么时候**：考试前一天，都看完了，想讲给朋友听却讲不出来
- **依据**：“她说‘我从没学过，从小处讲’，比做选择题更容易暴露没懂的地方。”——用户 A（考前突击的大学生）
- **目的**：刚学完时，能通过开口讲解确认自己是不是真懂了
- **怎么判断做到了**：实机测试 5 人中有 4 人不靠帮助完成一次审核，并说出一个自己卡住的地方

详细计划在 [goal.md](goal.md)（韩语）。

---

## 3. 使用的技术

| 技术 | 用在哪 | 文件 |
|---|---|---|
| Future · async/await | 读取课程、发送讲解并等待判定 | [`app/lib/api/http_api.dart`](../app/lib/api/http_api.dart) |
| StatelessWidget · StatefulWidget | 错误页没有会变的值，所以是 Stateless；审核页对话会变长，所以是 Stateful | [`widgets/error_view.dart`](../app/lib/widgets/error_view.dart)、[`features/audit/audit_scene.dart`](../app/lib/features/audit/audit_scene.dart) |
| Form · TextFormField 校验 | 登录（邮箱格式、密码）、设置密码、节点名称。填错时原因显示在那一栏下面，不会请求服务器 | [`features/auth/sign_in_scene.dart`](../app/lib/features/auth/sign_in_scene.dart)、[`set_password_scene.dart`](../app/lib/features/auth/set_password_scene.dart)、[`skill/edit_node.dart`](../app/lib/features/skill/edit_node.dart) |
| FutureBuilder 4 种状态 | 节点信息面板：加载中 · 出错 · 空 · 有数据 | [`features/map/node_sheet.dart`](../app/lib/features/map/node_sheet.dart) |
| Provider (ChangeNotifier) | `AppState`：审核结束后，首页的人生树和左侧面板（经验值）一起重新读取 | [`app/lib/app/app_state.dart`](../app/lib/app/app_state.dart)、[`app/providers.dart`](../app/lib/app/providers.dart) |
| 服务器读写 | **不用 json-server，用自己写的 FastAPI 服务器**（见下） | [`backend/app/routers/`](../backend/app/routers/) |
| 动画 + 减少动态效果 | 审核时新的一行在 220ms 内浮现 | [`widgets/enter_in.dart`](../app/lib/widgets/enter_in.dart) |
| 1 个欺骗性设计 + 诚实版本 | ◎ 设置 → 欺骗性设计示例 | [`features/stage/dark_pattern_scene.dart`](../app/lib/features/stage/dark_pattern_scene.dart) |

### 为什么用 FastAPI 而不是 json-server

AI 审核需要在服务器上调用 AI、计算分数。json-server 只是把存好的 JSON 返回出来，自己做不了这件事。AI 密钥也必须放在服务器上，不能放在应用里。

| 做什么 | 地址 |
|---|---|
| 读取 | `GET /api/courses`、`GET /api/courses/{id}/map`、`GET /api/skills/{id}/notes` |
| 写入 (POST) | `POST /api/skills/{id}/notes` 新增笔记，`POST /api/skills/{id}/group` 把子节点归组 |
| 修改 (PUT) | `PUT /api/notes/{id}` 修改笔记 |

数据存在数据库里，重开应用也还在。本地用 SQLite，线上用 Postgres。完整的 API 约定见 [api-contract.md](api-contract.md)，服务器运行时也可以在 `http://127.0.0.1:8000/docs` 查看。

---

## 4. 设计与实现

### 系统结构（3 层）

```mermaid
flowchart LR
    subgraph APP["app/ (Flutter)"]
        S["界面<br/>HomeScene · SkillScene · AuditScene"] --> C["状态<br/>AppState · StageController (ChangeNotifier)"]
        C --> R["Repository<br/>SelfInfinityApi → HttpApi"]
    end
    R -- "HTTP /api" --> B
    subgraph SERVER["backend/ (FastAPI)"]
        B["routers/"] --> SV["services/（固定代码）"]
        B --> AG["agents/（AI 角色）"]
        SV --> DB[("SQLite · Postgres")]
    end
```

界面不直接请求服务器，而是经过 `SelfInfinityApi`。测试和演示时只把它换成 `FakeApiClient`。

### 数据流：一次审核

1. **获取**：打开节点时，用 `GET /api/skills/{id}/overview` 读取要学的内容和记录
2. **整理**：转成 `SkillOverview` 模型，在节点信息面板里按 4 种状态显示
3. **展示**：开始审核后，审核官的第一个问题出现在对话里
4. **处理 · 写入**：发送讲解后，服务器向 AI 要 3 次判定，按多数决定，并存进数据库
5. **共享**：通过后 `AppState.markDataChanged()` → 首页的树变金色，左侧面板的经验值一起变化

### 5 个画面

| # | 画面 | 可用 | 做什么 |
|---|---|---|---|
| 1 | 首页（人生树） | ✅ | 课程和节点长成一棵树，显示接下来 3 个节点 |
| 2 | 节点 | ✅ | 要学的内容、笔记、过去的审核记录 |
| 3 | 审核 | ✅ | 用自己的话讲，审核官追问 |
| 4 | 判定 | ✅ | 通过 / 再来，漏掉的点和你说过的话。最下面一行浅色小字提示由 AI 判定、可能出错 |
| 5 | 我 | ✅ | 等级、能力值、今天要做的事、设置 |

---

## 5. 验证与思考

### 测试

| 检查 | 结果 |
|---|---|
| `flutter analyze` | 没有问题 |
| `flutter test` | 1,194 个通过，0 个失败（212 个只用于截图，跳过） |
| 服务器 `pytest` | 1,467 个通过，0 个失败 |
| GitHub CI | 每次 push 都跑上面两项（[`.github/workflows/ci.yml`](../.github/workflows/ci.yml)） |
| 审核准确度 | 50 个场景 × 3 次 = 145/150（96.7%）。本该不通过却放过的：2/72（[backend/eval/](../backend/eval/)） |

画面在手机比例（Galaxy S24，360×780）和 200% 大字下不溢出，由测试检查（[`app/test/a11y_test.dart`](../app/test/a11y_test.dart)）。

### FutureBuilder 4 种状态：节点信息面板

点节点后打开的信息面板里的审核记录部分（[`node_sheet.dart`](../app/lib/features/map/node_sheet.dart)），在手机比例 360×780 下截取。

<table>
  <tr>
    <td align="center" width="25%"><img src="screenshots/zh/state-loading.png" alt="加载中" width="180"><br><sub>加载中：安静的进度条，还不显示数字</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/state-error.png" alt="出错" width="180"><br><sub>出错：提示和“重试”</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/state-empty.png" alt="空" width="180"><br><sub>空：还没有审核记录</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/state-data.png" alt="有数据" width="180"><br><sub>有数据：最高分、尝试次数、记录</sub></td>
  </tr>
</table>

### 写入服务器：POST · PUT

节点 → 先学 → 我的笔记：新增一条笔记（POST），再修改它（PUT）。模板用的是 PATCH，我们的服务器用整条替换的 PUT（[`routers/notes.py`](../backend/app/routers/notes.py)）。

<table>
  <tr>
    <td align="center" width="25%"><img src="screenshots/zh/write-post-typed.png" alt="输入笔记" width="180"><br><sub>① 写下笔记并保存</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/write-post-saved.png" alt="POST 之后" width="180"><br><sub>② POST 后加入列表</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/write-put-editing.png" alt="修改笔记" width="180"><br><sub>③ 点一下就能改</sub></td>
    <td align="center" width="25%"><img src="screenshots/zh/write-put-saved.png" alt="PUT 之后" width="180"><br><sub>④ PUT 后显示“已编辑”</sub></td>
  </tr>
</table>

<details>
<summary><b>在真实 FastAPI 服务器上确认的记录（2026-12-10，本地，AI 用假回答）。当时用的是韩语笔记，按原样保留。</b></summary>

```text
# 新增笔记 (POST)
$ curl -X POST http://127.0.0.1:8765/api/skills/1/notes -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요."}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요.",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.353593Z"
}

# 修改笔记 (PUT)
$ curl -X PUT http://127.0.0.1:8765/api/notes/1 -d '{"content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)"}'
{
  "id": 1,
  "skill_id": 1,
  "content": "b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)",
  "created_at": "2026-12-10T06:50:08.353593Z",
  "updated_at": "2026-12-10T06:50:08.608145Z"
}

# 重新读取 (GET)：改过的内容还在数据库里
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

# 数据库文件（SQLite）里的那一行
$ sqlite3 evidence.db "select id, skill_id, content, created_at, updated_at from nodenote;"
1|1|b² − 4ac가 실근이 몇 개인지 결정해요. (판별식)|2026-12-10 06:50:08.353593|2026-12-10 06:50:08.608145
```

</details>

截图用的是演示数据（`FakeApiClient`）。重新截图：`SHOTS_DIR=/tmp/shots SHOTS_LANG=zh SHOTS_SCALE=2 flutter test test/screenshots_test.dart --plain-name "course evidence"`（其他语言换成 `ko` 或 `en`）。

### 实机

- **设备**：Samsung Galaxy S24（SM-S9210，Android 17），Release APK（`com.yonsei.gai3008.selfinfinity`），连接线上 FastAPI + Supabase 后端（2026-12-23）
- **发表视频 · 30 秒实机演示**：https://youtu.be/IqW8YbjVENw（05:47，含 29.8 秒 Galaxy S24 实机演示，部分公开）

<img src="../install.jpg" alt="Galaxy S24 实机安装图" width="520">

### 用户反馈

| 用户 | 说了什么 | 采纳 / 暂缓 / 不做 |
|---|---|---|
| 用户 A（考前突击大学生 · 手机首次使用） | “她说‘我从没学过，从小处讲’，比做选择题更容易暴露没懂的地方。但审核时看不到还剩几问；导览后设定还要问代价、胜利条件、身份、主线任务，最后才到建课程，想马上测一章不太方便。” | **暂缓**：① 显示“第 k 问 / 最多 N 问”（第 1 优先级）；② 把建课程提到设定第一步（第 3 优先级） |
| 用户 B（较真的理工科学生 · 未通过后申诉） | “详情页把漏洞和自己的原话放在一起很直观。但‘我没这么说’藏在 `⋯` 菜单里且不会当场重判；95 分却只有两颗星（实际看审核长度），界面没解释；手机打公式很痛苦；也需要写明‘AI 可能判错’。” | **部分采纳（`7774d97`）· 暂缓**：已在判定卡底部加入三语“AI 可能出错”提示；申诉后立即重判（第 2 优先级）、星数说明与公式输入暂缓 |
| 用户 C（自学上班族 · 两周每天 15 分钟） | “教训卡会在下次审核时回来，显示‘守住了’或‘又犯了’，很有用。但后端按 1/3/7/14/30 天安排复习却没有推送通知，不打开 App 就不知道；节点一多星图很难看清，最后只用‘大纲’。” | **暂缓**：每日复习推送与深链直达（第 4 优先级，需通知权限）；节点拥挤暂靠就地归组（`850e610`）与大纲视图应对 |

改进优先级：① 显示“第 k 问 / 最多 N 问” → ② 申诉后立即重判 → ③ 把建课程提到设定第一步 → ④ 增加复习提醒。

### 动画：为什么要动

审核时只有新来的那一行在 220ms 内浮现。在很长的对话里，用来告诉你刚来的话在哪。打开手机的“移除动画”（iOS 是“减弱动态效果”）后，它不动，直接出现。

### 欺骗性设计（다크패턴 / dark pattern）：预先勾选

这里的“dark pattern”指故意误导用户的界面设计，和黑色主题（深色模式）无关。只在 ◎ 设置 → **欺骗性设计示例** 里能看到。它不在真实的画面流程里，选了什么也不会保存或发送。

| | 欺骗性设计示例 | 诚实版本 |
|---|---|---|
| 初始状态 | 已经勾上 | 空着 |
| 字 | 又小又淡 | 和正文一样大 |
| 告诉你的 | “用于改进服务并提供给合作方” | 用什么、用多久、怎么关 |
| 结果 | 只按“继续”就算同意 | 只有自己勾选的人才算同意 |

用户通常不读勾选框，只按大按钮。所以一开始就勾上、把字做小，就会让人在不知情时同意把自己的讲解交给别人。诚实版本默认留空，用同样大小的字说明用什么、用多久。

<img src="screenshots/zh/dark-pattern.png" alt="欺骗性设计示例与诚实版本" width="240">

### 已知的限制

- 子节点归组不能撤销。删除归好的组，里面的节点也会一起删除。
- 200% 大字时，树的缩放按钮会隐藏。可以双指缩放，或用大纲视图。
- 还没有删除账号的功能，现在只能退出登录。

---

## 6. 运行方法

需要 Flutter 3.47 以上、Python 3.12 以上。

```bash
# 一次全部启动（服务器 + 网页应用）。没有 AI 密钥也会用假回答运行，不花钱
./run.sh                     # → http://127.0.0.1:8090

# 只启动服务器
cd backend
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
LLM_PROVIDER=mock .venv/bin/uvicorn app.main:app --port 8000

# 只启动应用
cd app && flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

| 运行目标 | 服务器地址 | 怎么改 |
|---|---|---|
| Chrome · macOS · iOS 模拟器 | `http://127.0.0.1:8000/api` | `--dart-define=API_BASE_URL=...` |
| Android 模拟器 | `http://10.0.2.2:8000/api` | `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api` |
| 实机（已部署的服务器） | 部署地址 | `scripts/build_phone.sh`（[w13-device.md](w13-device.md)） |
| 不连服务器（演示） | 无 | `--dart-define=USE_FAKE_API=true` |

提交前检查：

```bash
cd app && flutter analyze && flutter test
cd backend && .venv/bin/python -m pytest -q
```

---

## 7. 参考资料与 AI 使用记录

### 参考资料

- Flutter 官方文档 https://docs.flutter.dev · provider https://pub.dev/packages/provider · FastAPI https://fastapi.tiangolo.com
- 期末指南 https://gai3008-final-a6099841.miri.dev · 起始模板 https://github.com/hongsw/gai3008-final-starter
- 本仓库的设计文档：[WHITEPAPER](WHITEPAPER.md)、[DESIGN](DESIGN.md)、[api-contract](api-contract.md)

### AI 使用记录

AI 工具遵守的规则在 [AGENTS.md](../AGENTS.md)。从 2026-12-10 起，每个提交的最后一行都写 `AI: 工具 / 采纳 / 修改 / 放弃`（按课程要求用韩语写）。之前的提交没有这一行；我们约定不用改写历史的命令（`--amend`、`rebase`、`push --force`），所以保持原样，改为在 [progress.md](progress.md) 里每个提交记一行。

| 工具 | 采纳 | 修改 | 放弃 |
|---|---|---|---|
| Claude Code | 子节点太多的节点不删除，就地归组 | 欺骗性设计的结果原本用 toast 显示，改成卡片里的文字（手机上 toast 会挡住按钮） | 整个删掉 LLM 节点（24 个子节点和记录都会没了） |
| Claude Code | 用手机比例 360×780 重新检查所有画面 | 韩语在词中间换行的问题 | 按宽屏截的截图 |

详细记录和各项选择的理由在 [menu.md](menu.md)、[progress.md](progress.md)（韩语）。

---

作者：个人项目（按课程规定不写真名）
