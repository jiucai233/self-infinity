#!/usr/bin/env python3
"""Build Self-Infinity's 11-slide GAI3008-01 final presentation (HTML, PDF, PPTX).

Outputs in docs/presentation/:
  - slides.html
  - self-infinity-final.pdf  (11 pages, 1920x1080)
  - self-infinity-final.pptx (11 slides, 13.333x7.5 in, with Korean speaker notes)

Preview PNGs are written to /tmp/si-slides-preview/ so temporary images stay out of git.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

from PIL import Image
from pptx import Presentation
from pptx.util import Inches
import pypdf

HERE = Path(__file__).resolve().parent
DOCS = HERE.parent
ROOT = DOCS.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PREVIEW_DIR = Path("/tmp/si-slides-preview")

ICON_SVG = """<svg viewBox="0 0 120 120" width="96" height="96" aria-label="Self-Infinity 앱 아이콘">
  <rect width="120" height="120" rx="28" fill="#1A1A19" stroke="#343430" stroke-width="1.5"/>
  <g stroke="#8E8E87" stroke-width="1.8" fill="none" opacity=".85">
    <path d="M60 62L34 42M60 62L88 38M60 62L40 90M60 62L86 86M34 42L22 58M88 38L98 54"/>
  </g>
  <g fill="#8E8E87">
    <circle cx="34" cy="42" r="3.4"/><circle cx="22" cy="58" r="2.6"/>
    <circle cx="98" cy="54" r="2.6"/><circle cx="40" cy="90" r="3"/>
  </g>
  <circle cx="88" cy="38" r="13" fill="#F0B23E" opacity=".24"/>
  <circle cx="88" cy="38" r="6.5" fill="#F0B23E"/>
  <circle cx="86" cy="86" r="10" fill="#F0B23E" opacity=".22"/>
  <circle cx="86" cy="86" r="5" fill="#F0B23E"/>
  <path d="M60 48l3.4 10.6L74 62l-10.6 3.4L60 76l-3.4-10.6L46 62l10.6-3.4z" fill="#EEEEE9"/>
</svg>"""

ARCH_SVG = """<svg viewBox="0 0 1020 620" width="100%" height="100%" aria-label="3층 시스템 아키텍처">
  <defs>
    <marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M 0 1 L 8 5 L 0 9 z" fill="#565651"/>
    </marker>
    <marker id="arr-gold" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M 0 1 L 8 5 L 0 9 z" fill="#8A5B0C"/>
    </marker>
  </defs>

  <!-- Flutter App Container -->
  <rect x="20" y="20" width="430" height="580" rx="24" fill="#FBFBF8" stroke="#DEDED8" stroke-width="2"/>
  <text x="52" y="64" font-size="22" font-weight="600" fill="#151514">app/ (Flutter · Dart)</text>
  <text x="52" y="92" font-size="16" fill="#696963">화면은 서버를 직접 부르지 않음</text>

  <!-- Layer 1: Screens -->
  <rect x="52" y="122" width="366" height="112" rx="16" fill="#F5F5F1" stroke="#C6C6BF" stroke-width="1.5"/>
  <text x="74" y="158" font-size="15" font-weight="600" fill="#8A5B0C">UI · 화면 (5개)</text>
  <text x="72" y="190" font-size="18" font-weight="600" fill="#151514">HomeScene · SkillScene · AuditScene</text>
  <text x="74" y="216" font-size="15" fill="#565651">go_router · Form 검증 · FutureBuilder 4상태</text>

  <line x1="235" y1="234" x2="235" y2="278" stroke="#565651" stroke-width="2.2" marker-end="url(#arr)"/>

  <!-- Layer 2: Provider State -->
  <rect x="52" y="284" width="366" height="112" rx="16" fill="#FDF8EA" stroke="#F0B23E" stroke-width="2"/>
  <text x="74" y="320" font-size="15" font-weight="600" fill="#8A5B0C">상태 관리 · Provider (ChangeNotifier)</text>
  <text x="74" y="352" font-size="20" font-weight="600" fill="#151514">AppState · StageController</text>
  <text x="74" y="378" font-size="15" fill="#565651">markDataChanged() → 홈 나무와 경험치 동시 갱신</text>

  <line x1="235" y1="396" x2="235" y2="440" stroke="#565651" stroke-width="2.2" marker-end="url(#arr)"/>

  <!-- Layer 3: Repository -->
  <rect x="52" y="446" width="366" height="122" rx="16" fill="#1A1A19"/>
  <text x="74" y="482" font-size="15" font-weight="600" fill="#F0B23E">Repository 경계 (추상 인터페이스)</text>
  <text x="74" y="514" font-size="20" font-weight="600" fill="#EEEEE9">SelfInfinityApi → HttpApi</text>
  <text x="74" y="544" font-size="15" fill="#C6C6BF">테스트·데모에서는 FakeApiClient로 교체</text>

  <!-- HTTP Arrow -->
  <line x1="418" y1="507" x2="564" y2="310" stroke="#8A5B0C" stroke-width="2.8" marker-end="url(#arr-gold)"/>
  <rect x="444" y="388" width="114" height="36" rx="10" fill="#F5E6C3" stroke="#F0B23E" stroke-width="1.5"/>
  <text x="501" y="412" text-anchor="middle" font-size="16" font-weight="600" fill="#8A5B0C">HTTP /api</text>

  <!-- Backend Container -->
  <rect x="570" y="20" width="430" height="580" rx="24" fill="#FBFBF8" stroke="#DEDED8" stroke-width="2"/>
  <text x="602" y="64" font-size="22" font-weight="600" fill="#151514">backend/ (FastAPI · Python)</text>
  <text x="602" y="92" font-size="16" fill="#696963">AI 키 보관 · 다수결 판정 · DB 영구 저장</text>

  <!-- Routers -->
  <rect x="602" y="122" width="366" height="106" rx="16" fill="#F5F5F1" stroke="#C6C6BF" stroke-width="1.5"/>
  <text x="624" y="158" font-size="15" font-weight="600" fill="#8A5B0C">API 라우터</text>
  <text x="624" y="188" font-size="20" font-weight="600" fill="#151514">routers/</text>
  <text x="624" y="212" font-size="15" fill="#565651">courses · skills · audits · notes · profile</text>

  <line x1="710" y1="228" x2="695" y2="274" stroke="#565651" stroke-width="2.2" marker-end="url(#arr)"/>
  <line x1="860" y1="228" x2="875" y2="274" stroke="#565651" stroke-width="2.2" marker-end="url(#arr)"/>

  <!-- Services & Agents -->
  <rect x="602" y="280" width="174" height="128" rx="16" fill="#F5F5F1" stroke="#C6C6BF" stroke-width="1.5"/>
  <text x="620" y="314" font-size="14" font-weight="600" fill="#8A5B0C">정해진 코드</text>
  <text x="620" y="346" font-size="19" font-weight="600" fill="#151514">services/</text>
  <text x="620" y="374" font-size="14" fill="#565651">다수결 계산</text>
  <text x="620" y="394" font-size="14" fill="#565651">XP·노트 저장</text>

  <rect x="794" y="280" width="174" height="128" rx="16" fill="#FDF8EA" stroke="#F0B23E" stroke-width="1.8"/>
  <text x="812" y="314" font-size="14" font-weight="600" fill="#8A5B0C">AI 역할</text>
  <text x="812" y="346" font-size="19" font-weight="600" fill="#151514">agents/</text>
  <text x="812" y="374" font-size="14" fill="#565651">심사관 · 반론</text>
  <text x="812" y="394" font-size="14" fill="#565651">교훈 카드 기록</text>

  <line x1="785" y1="408" x2="785" y2="452" stroke="#565651" stroke-width="2.2" marker-end="url(#arr)"/>

  <!-- Database -->
  <rect x="602" y="458" width="366" height="110" rx="16" fill="#1A1A19"/>
  <text x="624" y="494" font-size="15" font-weight="600" fill="#F0B23E">영구 저장소</text>
  <text x="622" y="526" font-size="18.5" font-weight="600" fill="#EEEEE9">SQLite (로컬) · Postgres (배포)</text>
  <text x="624" y="552" font-size="15" fill="#C6C6BF">앱을 다시 켜도 노트·심사 기록이 유지됨</text>
</svg>"""


def slide_header(tag: str, time_str: str, title: str, dark: bool = False) -> str:
    cls = "hdr dark" if dark else "hdr"
    return f"""<div class="{cls}">
  <div class="hdr-left">
    <span class="tag">{tag}</span>
    <span class="time">{time_str}</span>
  </div>
  <h1>{title}</h1>
  <div class="hdr-brand">Self-Infinity</div>
</div>"""


def slide_footer(page: int, total: int, note: str, dark: bool = False) -> str:
    cls = "ftr dark" if dark else "ftr"
    return f"""<div class="{cls}">
  <span>{note}</span>
  <span>{page} / {total}</span>
</div>"""


SLIDES = [
    # 1. Cover
    {
        "dark": True,
        "notes": (
            "[0:00 시작]\n"
            "안녕하세요, GAI3008-01 응용모바일프로그래밍 기말 발표를 맡은 Self-Infinity 발표자입니다. "
            "Self-Infinity는 내가 배운 내용을 내 말로 설명해야만 통과하는 공부 앱입니다. "
            "오늘 6분 동안 문제 정의부터 설계 결정, 실기기 데모, 알리기 계획, 그리고 이번 학기 배운 점을 말씀드리겠습니다."
        ),
        "body": lambda idx, tot: f"""
<div class="cover-wrap">
  <div class="cover-left">
    <div class="cover-top">
      {ICON_SVG}
      <div class="cover-badges">
        <span class="pill-dark">GAI3008-01 기말 발표 · 개인 프로젝트</span>
        <span class="pill-gold">v2.0 최종 제출</span>
      </div>
    </div>
    <h1 class="cover-title serif">Self-Infinity</h1>
    <p class="cover-sub">내 말로 설명해야 통과하는 공부 앱</p>
    <p class="cover-desc">읽은 내용을 내 말로 설명하면 AI 심사관이 처음 배우는 사람처럼 되묻고,<br>막히는 곳을 시험 전에 찾아 줍니다. 통과한 노드는 인생 나무에서 금색으로 빛납니다.</p>
    <div class="cover-toc">
      <div><span>0:00–1:00</span><b>1. 문제</b></div>
      <div><span>1:00–2:30</span><b>2. 설계 결정</b></div>
      <div><span>2:30–4:00</span><b>3. 실기기 데모</b></div>
      <div><span>4:00–5:00</span><b>4. 알리기</b></div>
      <div><span>5:00–6:00</span><b>5. 배운 것</b></div>
    </div>
  </div>
  <div class="cover-right">
    <div class="phone-frame cover-phone">
      <img src="../screenshots/home.png" alt="홈: 인생 나무 화면"/>
    </div>
    <p class="phone-cap">홈 화면: 인생 나무와 다음 노드 (360×780)</p>
  </div>
</div>
{slide_footer(idx, tot, "Self-Infinity · GAI3008-01 응용모바일프로그래밍 기말 프로젝트", dark=True)}""",
    },
    # 2. Problem Definition
    {
        "dark": False,
        "notes": (
            "[0:00–0:35 문제 정의]\n"
            "이 앱은 강의 영상과 AI 요약으로 혼자 시험을 준비하는 대학생을 위한 앱입니다. "
            "시험 전날 다 읽었다고 생각했는데, 막상 친구에게 설명하려고 하면 말이 막히는 순간을 바꿉니다. "
            "목적은 공부를 마친 직후 내가 정말 이해했는지 말로 설명해 확인하는 것이고, "
            "실기기 테스트에서 5명 중 4명이 도움 없이 심사 1번을 끝내고 자기가 막힌 곳 1개를 직접 말하는 것을 기준으로 삼았습니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("1. 문제", "0:00–0:35", "다 읽었는데 설명하려니 말이 막히는 순간을 바꿉니다")}
<div class="grid-2-prob">
  <div class="col">
    <div class="card hero-quote">
      <span class="kicker">핵심 문장</span>
      <p class="serif big-quote">“읽은 것과 설명할 수 있는 것은 다르다.<br>그 차이를 시험 전에 확인한다.”</p>
    </div>
    <div class="card">
      <dl class="kv">
        <div><dt>누구</dt><dd>강의 영상과 AI 요약으로 혼자 시험을 준비하는 대학생</dd></div>
        <div><dt>어떤 순간</dt><dd>시험 전날, 요약본을 다 읽었는데 친구에게 설명하려니 말이 막힐 때</dd></div>
        <div><dt>목적</dt><dd>공부를 마친 직후, 정말 이해했는지 내 말로 설명해 빈 곳을 확인한다</dd></div>
        <div><dt>성공 기준</dt><dd>실기기 테스트 5명 중 4명이 도움 없이 심사 1번을 끝내고 막힌 곳 1개를 말한다</dd></div>
      </dl>
    </div>
    <div class="card warn-soft">
      <span class="kicker">근거 · 실제 사용자 반응 (사용자 A · 3명 피드백 수록)</span>
      <p style="font-size:18px;color:#151514">“'처음 배운 적이 없다, 작은 것부터 말하라'고 되물어서 객관식보다 모르는 부분이 잘 드러났다.”</p>
      <p style="font-size:14px;color:#565651;margin-top:6px">시험 전날 벼락치기 대학생(사용자 A) · 상세 피드백과 우선순위는 8장</p>
    </div>
  </div>
  <div class="col right-phones">
    <div class="mini-trio">
      <figure class="mini-shot">
        <div class="phone-frame sm"><img src="../screenshots/home.png" alt="인생 나무"/></div>
        <figcaption><b>1. 나무로 보기</b><span>주제가 노드로 달림</span></figcaption>
      </figure>
      <figure class="mini-shot">
        <div class="phone-frame sm"><img src="../screenshots/audit.png" alt="심사 대화"/></div>
        <figcaption><b>2. 말로 설명</b><span>AI가 처음처럼 되물음</span></figcaption>
      </figure>
      <figure class="mini-shot">
        <div class="phone-frame sm"><img src="../screenshots/passed.png" alt="통과 판정"/></div>
        <figcaption><b>3. 금색 통과</b><span>빠진 점·교훈 카드</span></figcaption>
      </figure>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "docs/goal.md · README.md 2장")}""",
    },
    # 3. Midterm -> Final Delta
    {
        "dark": False,
        "notes": (
            "[0:35–1:00 중간 → 기말에서 달라진 것]\n"
            "중간고사 이후 기말까지 단순히 화면만 보이던 앱을 실제로 동작하는 앱으로 키웠습니다. "
            "홈과 인생 나무를 한 화면으로 합쳤고, 백엔드에서 50개 시나리오를 3번씩 돌려 심사 AI를 145/150으로 점검했습니다. "
            "실기기 배포 서버 연결, Form 검증과 48px 터치·동작 줄이기, 다크패턴 예시 페이지, 그리고 오늘 최종적으로 앱 아이콘 교체와 판정 카드 내 AI 안내 한 줄까지 반영했습니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("1. 문제 · 변화", "0:35–1:00", "중간 → 기말: 화면만 있던 앱에서 실제로 도는 앱으로")}
<div class="delta-layout">
  <div class="card delta-mid">
    <span class="kicker">중간고사 시점</span>
    <h2>화면 흐름 중심의 초기 앱</h2>
    <ul class="clean-list">
      <li>인생 나무와 홈이 나뉘어 있고 데모 흐름 위주</li>
      <li>모바일 비율(360×780) · 큰 글씨 200% 검증 전</li>
      <li>실기기 패키지 ID · 배포 서버 연결 분리 전</li>
      <li>접근성(Reduce Motion), 다크패턴 비교, AI 안내 문구 없음</li>
    </ul>
    <div class="todo-box compact">
      <span class="todo-tag">중간 발표 상태 보충 [직접 입력]</span>
      <p>[중간 발표 자료 기준 상태를 한 줄로 보충]</p>
    </div>
  </div>
  <div class="delta-arrow">→</div>
  <div class="card delta-fin">
    <span class="kicker">기말 v2.0 (실제 git 커밋 기록)</span>
    <table class="data-tbl">
      <thead><tr><th>날짜</th><th>달라진 점</th><th>커밋</th></tr></thead>
      <tbody>
        <tr><td>11/04</td><td>홈과 인생 나무를 한 화면으로 통합</td><td><code>7dc1427</code></td></tr>
        <tr><td>11/18</td><td>심사 AI 50개 시나리오 × 3회 점검 (145/150)</td><td><code>ef67732</code></td></tr>
        <tr><td>11/26</td><td>휴대폰 빌드 분리(<code>com.yonsei.gai3008.selfinfinity</code>) 및 Galaxy S24 프로파일링</td><td><code>aa59386</code> · <code>21f53cc</code></td></tr>
        <tr><td>12/04</td><td>Form 검증, 48px 터치, 200% 글씨 대응, 220ms + Reduce Motion</td><td><code>1f10437</code> · <code>de22aac</code></td></tr>
        <tr><td>12/10</td><td>다크패턴 예시 1개(미리 체크된 선택) + 정직한 버전, 3개 언어 README</td><td><code>dce95cd</code> · <code>54ad21c</code></td></tr>
        <tr><td>12/17</td><td>별자리 나무 앱 아이콘 교체, 판정 카드 내 AI 안내 한 줄(한·영·중)</td><td><code>21d8454</code> · <code>7774d97</code></td></tr>
      </tbody>
    </table>
  </div>
</div>
{slide_footer(idx, tot, "모든 항목은 실제 git log 커밋 해시 기준")}""",
    },
    # 4. System Architecture
    {
        "dark": False,
        "notes": (
            "[1:00–1:45 설계 결정: 시스템 아키텍처]\n"
            "설계는 3층 구조입니다. Flutter 앱 쪽에서는 화면이 서버를 직접 부르지 않고, ChangeNotifier 상태층을 거쳐 오직 SelfInfinityApi 추상 인터페이스로만 통신합니다. "
            "테스트와 오프라인 데모에서는 이것만 FakeApiClient로 바꿔 끼워 서버 없이 1,194개 테스트를 돌립니다. "
            "서버는 수업 기본 템플릿의 json-server 대신 직접 만든 FastAPI를 썼습니다. 이유는 AI 심사는 서버가 AI 모델을 호출해 다수결로 채점해야 하고, 무엇보다 AI API 키를 앱이 아니라 서버에만 두어야 하기 때문입니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("2. 설계 결정", "1:00–1:45", "3층 아키텍처와 json-server 대신 FastAPI를 쓴 이유")}
<div class="arch-layout">
  <div class="arch-svg-box">
    {ARCH_SVG}
  </div>
  <div class="arch-side">
    <div class="card">
      <span class="kicker">핵심 경계</span>
      <h3>Repository 패턴 (<code>SelfInfinityApi</code>)</h3>
      <p>화면은 <code>http</code> 패키지를 직접 부르지 않습니다. 실행 시엔 <code>HttpApi</code>를, 테스트·오프라인 데모 시엔 <code>FakeApiClient</code>를 주입합니다.</p>
    </div>
    <div class="card warn-soft">
      <span class="kicker">왜 json-server가 아니라 FastAPI인가</span>
      <ul class="clean-list">
        <li><b>AI 채점 로직</b>: json-server는 정적 JSON만 반환. 서버에서 AI 3회 판정·다수결 계산이 필요.</li>
        <li><b>API 키 보안</b>: OpenAI·Claude 등 키는 서버 <code>.env</code>에만 보관, 앱 코드에 두지 않음.</li>
        <li><b>진짜 읽기·쓰기</b>: <code>POST /api/skills/&#123;id&#125;/notes</code>, <code>PUT /api/notes/&#123;id&#125;</code>로 SQLite·Postgres에 영구 저장.</li>
      </ul>
    </div>
    <div class="card dark-mini">
      <span>검증된 실제 서버 API</span>
      <b><code>GET</code> · <code>POST</code> · <code>PUT</code> + <code>curl</code> / SQLite 확인 완료</b>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "app/lib/api/api.dart · http_api.dart · backend/app/routers/")}""",
    },
    # 5. Data Flow & Flutter Tech + 4 States
    {
        "dark": False,
        "notes": (
            "[1:45–2:30 데이터 흐름 & Flutter 핵심 기술]\n"
            "데이터 흐름은 심사 한 번을 기준으로 5단계입니다. 노드를 열면 overview를 가져와 SkillOverview 모델로 정리하고, "
            "노드 정보 창의 FutureBuilder에서 로딩·오류·빈·데이터 4상태로 보여 줍니다. "
            "설명을 보내면 서버가 AI 판정 3회를 거쳐 DB에 쓰고, 통과하면 Provider인 AppState가 notifyListeners를 호출해 홈의 인생 나무와 경험치를 함께 갱신합니다. "
            "로그인·노드 편집의 Form 검증과 Stateless·Stateful 분리까지 필수 기술 4가지를 모두 실제 코드에 적용했습니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("2. 설계 결정 · 데이터 흐름", "1:45–2:30", "데이터 흐름 5단계와 Flutter 필수 기술 · 4상태 구현")}
<div class="flow-strip">
  <div class="flow-step"><span>1. 가져오기</span><b>GET overview</b><small>배울 내용·기록 수신</small></div>
  <div class="flow-arr">→</div>
  <div class="flow-step"><span>2. 정리하기</span><b>SkillOverview</b><small>JSON → Dart 모델 변환</small></div>
  <div class="flow-arr">→</div>
  <div class="flow-step"><span>3. 보여 주기</span><b>4상태 UI</b><small>로딩·오류·빈·데이터</small></div>
  <div class="flow-arr">→</div>
  <div class="flow-step"><span>4. 가공·쓰기</span><b>FastAPI 판정</b><small>AI 3회 다수결 + DB 저장</small></div>
  <div class="flow-arr">→</div>
  <div class="flow-step gold"><span>5. 공유하기</span><b>AppState 갱신</b><small>나무 금색 + 경험치 반영</small></div>
</div>
<div class="tech-states-grid">
  <div class="card">
    <span class="kicker">수업 필수 기술 → 실제 파일</span>
    <table class="data-tbl compact">
      <thead><tr><th>기술</th><th>어디에</th><th>파일</th></tr></thead>
      <tbody>
        <tr><td><b>Future · async/await</b></td><td>코스 로드, 설명 전송·판정 대기</td><td><code>api/http_api.dart</code></td></tr>
        <tr><td><b>Stateless · Stateful</b></td><td>오류 뷰(고정) vs 심사 대화(누적)</td><td><code>widgets/error_view.dart</code> · <code>audit_scene.dart</code></td></tr>
        <tr><td><b>Form · 입력 검증</b></td><td>로그인·비밀번호·노드 이름 (칸 아래 오류)</td><td><code>sign_in_scene.dart</code> · <code>edit_node.dart</code></td></tr>
        <tr><td><b>FutureBuilder 4상태</b></td><td>노드 정보 창 심사 기록</td><td><code>features/map/node_sheet.dart</code></td></tr>
        <tr><td><b>Provider</b></td><td><code>AppState</code> 통과 후 홈·패널 동시 갱신</td><td><code>app/app_state.dart</code> · <code>providers.dart</code></td></tr>
      </tbody>
    </table>
  </div>
  <div class="card">
    <span class="kicker">FutureBuilder 4상태 실제 캡처 (360×780)</span>
    <div class="states-row">
      <figure><div class="phone-frame xs"><img src="../screenshots/state-loading.png" alt="로딩"/></div><figcaption>로딩</figcaption></figure>
      <figure><div class="phone-frame xs"><img src="../screenshots/state-error.png" alt="오류"/></div><figcaption>오류</figcaption></figure>
      <figure><div class="phone-frame xs"><img src="../screenshots/state-empty.png" alt="빈 상태"/></div><figcaption>빈 상태</figcaption></figure>
      <figure><div class="phone-frame xs"><img src="../screenshots/state-data.png" alt="데이터"/></div><figcaption>데이터</figcaption></figure>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "app/lib/features/map/node_sheet.dart · app/lib/app/app_state.dart")}""",
    },
    # 6. Demo Part 1: 5 Screens Flow & Galaxy S24
    {
        "dark": False,
        "notes": (
            "[2:30–3:20 실기기 데모: 화면 5개 흐름]\n"
            "이제 실기기 Galaxy S24에서 5개 화면 흐름을 보시겠습니다. "
            "첫째 홈 인생 나무에서 다음 노드를 누르고, 둘째 노드 창에서 배울 내용과 노트·지난 기록을 확인합니다. "
            "셋째 심사 화면에서 내 말로 설명하면 AI가 처음 배우는 사람처럼 되묻고, 넷째 판정 화면에서 통과하면 나무의 노드가 금색으로 바뀝니다. "
            "다섯째 나 화면에서 통과한 경험치와 레벨이 올라간 것을 확인합니다. Profile 모드 측정 결과 Cold Start 435ms, 120FPS, Jank 0건입니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("3. 실기기 데모", "2:30–3:20", "화면 5개 흐름과 Galaxy S24 실기기 성능 기준")}
<div class="screens-bar">
  <div class="sc-pill active"><b>① 홈</b><span>인생 나무 · 다음 노드</span></div>
  <span>→</span>
  <div class="sc-pill"><b>② 노드</b><span>배울 내용 · 노트 · 4상태</span></div>
  <span>→</span>
  <div class="sc-pill active"><b>③ 심사</b><span>내 말로 설명 · AI 되물음</span></div>
  <span>→</span>
  <div class="sc-pill active"><b>④ 판정</b><span>통과/다시 · AI 안내</span></div>
  <span>→</span>
  <div class="sc-pill"><b>⑤ 나</b><span>레벨 · XP · 다크패턴 예시</span></div>
</div>
<div class="demo-grid">
  <div class="demo-phones">
    <figure class="demo-shot">
      <div class="phone-frame md"><img src="../screenshots/home.png" alt="홈 인생 나무"/></div>
      <figcaption><b>① 홈 (인생 나무)</b><span>금색 = 통과 노드</span></figcaption>
    </figure>
    <figure class="demo-shot">
      <div class="phone-frame md"><img src="../screenshots/audit.png" alt="심사"/></div>
      <figcaption><b>③ 심사 (대화형)</b><span>새 줄 220ms 떠오름</span></figcaption>
    </figure>
    <figure class="demo-shot">
      <div class="phone-frame md"><img src="../screenshots/passed.png" alt="판정 통과"/></div>
      <figcaption><b>④ 판정 (통과)</b><span>하단 AI 주의 문구</span></figcaption>
    </figure>
  </div>
  <div class="demo-metrics">
    <div class="card">
      <span class="kicker">Galaxy S24 (SM-S9210 · Android 17 · Profile 모드)</span>
      <div class="metric-cards">
        <div><strong>435 ms</strong><span>Cold Start (TotalTime)</span></div>
        <div><strong>120 FPS</strong><span>평균 주사율 · Jank 0건</span></div>
        <div><strong>18.2 MB</strong><span>Dart Heap (안정 유지)</span></div>
      </div>
      <p class="muted-note">UI 평균 약 2.5 ms · Raster 약 4.5 ms (120Hz 예산 8.3 ms 이내)</p>
    </div>
    <div class="card warn-soft">
      <span class="kicker">실기기 촬영 완료 · 2026-12-23</span>
      <p style="font-size:18px;color:#151514"><b>Galaxy S24 (SM-S9210) · Release APK · 배포 서버(Supabase + Vercel)</b></p>
      <p style="font-size:15px;color:#565651;margin-top:6px">설치 사진(<code>docs/install.jpg</code>) · 30초 데모(29.8초) 편집 완료 · 네트워크 끊김 시 작성 중인 답 유지</p>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "docs/w13-profiling-report.md · 5개 화면 전체 실제 동작")}""",
    },
    # 7. Demo Part 2: Animation + Reduce Motion + POST/PUT
    {
        "dark": False,
        "notes": (
            "[3:20–4:00 실기기 데모: 애니메이션 · Reduce Motion · 서버 쓰기]\n"
            "애니메이션은 심사 대화에서 새로 온 줄 한 줄만 220ms 동안 12px 떠오르도록 넣었습니다. "
            "왜 움직이느냐면, 긴 대화에서 방금 도착한 말이 어디인지 맥락을 알려 주기 위해서입니다. "
            "그리고 안드로이드 '애니메이션 삭제'나 iOS '동작 줄이기'를 켜면 MediaQuery.disableAnimationsOf를 확인해 즉시 멈춥니다. "
            "오른쪽은 노드 노트 추가 POST와 수정 PUT의 실제 동작 화면으로, FastAPI DB에 남아 앱을 재실행해도 유지됩니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("3. 실기기 데모 · 핵심 증거", "3:20–4:00", "220ms 애니메이션 + 동작 줄이기, 그리고 실제 서버 쓰기(POST·PUT)")}
<div class="grid-2-even">
  <div class="card">
    <span class="kicker">애니메이션 &amp; 접근성 (<code>enter_in.dart</code> · <code>motion.dart</code>)</span>
    <h2>왜 움직이나?</h2>
    <p class="lead-p">“긴 대화에서 방금 온 말이 어디인지 알려 주기 위해, 새로 들어온 한 줄만 <b>220ms</b> 동안 12px 떠오릅니다.”</p>
    <div class="rule-list">
      <div><b>한 번에 한 줄만</b><span>이어서 하는 심사의 기존 줄은 움직이지 않음</span></div>
      <div><b>동작 줄이기(Reduce Motion)</b><span><code>MediaQuery.disableAnimationsOf(context)</code> 켜짐 → 즉시 표시 &amp; 화면 전환 0ms</span></div>
      <div><b>90초 데모 순서</b><span>홈(10s) → 노드(10s) → 심사(30s) → 판정(10s) → 시스템 애니메이션 삭제 켜기(15s) → 나(15s)</span></div>
    </div>
    <div class="code-pill"><code>app/lib/widgets/enter_in.dart</code> · <code>app/test/reduce_motion_test.dart</code></div>
  </div>
  <div class="card">
    <span class="kicker">서버에 쓰기: POST 추가 · PUT 수정 (<code>routers/notes.py</code>)</span>
    <div class="write-trio">
      <figure><div class="phone-frame xs"><img src="../screenshots/write-post-typed.png" alt="입력"/></div><figcaption>① 노트 작성</figcaption></figure>
      <figure><div class="phone-frame xs"><img src="../screenshots/write-post-saved.png" alt="POST 완료"/></div><figcaption>② POST 저장</figcaption></figure>
      <figure><div class="phone-frame xs"><img src="../screenshots/write-put-saved.png" alt="PUT 완료"/></div><figcaption>③ PUT 수정됨</figcaption></figure>
    </div>
    <div class="terminal-box">
      <code>$ curl -X POST .../api/skills/1/notes &amp;&amp; curl -X PUT .../api/notes/1</code>
      <span>SQLite <code>nodenote</code> 행 저장 확인 (2026-12-10 로컬 FastAPI 실측 기록)</span>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "app/lib/widgets/enter_in.dart · backend/app/routers/notes.py")}""",
    },
    # 8. Notify Part 1: User Reviews & Dark Pattern
    {
        "dark": False,
        "notes": (
            "[4:00–4:30 알리기: 사용자 리뷰 & 다크패턴 비교]\n"
            "알리기 섹션입니다. 먼저 사용자 A, B, C 세 명의 피드백과 반영·보류 우선순위를 정리했습니다. "
            "AI가 틀릴 수 있다는 안내는 판정 카드 하단에 반영했고, 앞으로는 질문 수 표시, 이의 제기 즉시 재판정, 코스 만들기 첫 단계 이동, 복습 푸시 알림 순으로 고칠 계획입니다. "
            "오른쪽은 학습용 다크패턴 비교 화면입니다. 6가지 유형 중 '미리 체크된 선택' 하나만 설정 메뉴 안의 별도 예시 페이지에 두었습니다. "
            "다크패턴 예시는 내 설명 제공 동의 상자가 처음부터 체크되어 있고 글씨가 작고 흐려 계속 버튼만 눌러도 동의하게 됩니다. "
            "반면 정직한 버전은 빈 상자에서 시작해 무엇을, 언제까지 쓰는지 같은 크기로 명확히 알려 줍니다. 실제 저장이나 전송은 하지 않습니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("4. 알리기", "4:00–4:30", "사용자 리뷰 기록과 다크패턴 1개 비교 (미리 체크된 선택)")}
<div class="grid-2-notify">
  <div class="col">
    <div class="card">
      <span class="kicker">사용자 리뷰 (실명·학번·연락처 금지)</span>
      <table class="data-tbl compact">
        <thead><tr><th>사용자</th><th>핵심 반응 · 불편한 점</th><th>결정</th></tr></thead>
        <tbody>
          <tr><td><b>사용자 A</b><br><span style="font-size:13px;color:#696963">시험 전날 대학생</span></td><td>객관식보다 모르는 곳이 잘 드러남 · 남은 질문 수 안 보임 · 설정 후 마지막에 코스 생성</td><td><b>보류</b><br><span style="font-size:13px;color:#8A5B0C">1·3순위</span></td></tr>
          <tr><td><b>사용자 B</b><br><span style="font-size:13px;color:#696963">이공계 학생</span></td><td>원문 대조 좋음 · 이의 제기 즉시 재판정 없음 · 별점·수식 불편 · AI 오판 고지 필요</td><td><b>일부 반영</b><br><span style="font-size:13px;color:#8A5B0C">7774d97·2순위</span></td></tr>
          <tr><td><b>사용자 C</b><br><span style="font-size:13px;color:#696963">2주 독학 직장인</span></td><td>교훈 카드 '지킴/다시 발생' 좋음 · 복습 푸시 알림 없음 · 노드 과밀 시 개요 사용</td><td><b>보류</b><br><span style="font-size:13px;color:#8A5B0C">4순위</span></td></tr>
        </tbody>
      </table>
      <p style="font-size:14px;color:#565651;margin-top:10px">개선 순서: <b>① 질문 진행 표시 → ② 즉시 재판정 → ③ 코스 생성 첫 단계 → ④ 복습 알림</b></p>
    </div>
    <div class="card warn-soft">
      <span class="kicker">AI 생성물 투명성 (윤리 정책 준수)</span>
      <p><b>앱 내 표시</b> (<code>7774d97</code>): 판정 카드 맨 아래 한·영·중 3개 언어로 “AI가 질문하고 판정해요. 틀릴 수 있으니 중요한 내용은 다시 확인하세요.”를 명시.</p>
      <p style="margin-top:8px"><b>스토어 페이지 표시</b>: 상단 경고 카드에 질문·판정·점수 모두 AI 생성물임을 별도 고지.</p>
    </div>
  </div>
  <div class="card dark-pattern-card">
    <div class="dp-left">
      <span class="kicker">◎ 설정 → 다크패턴 예시 (1개만, 저장·전송 없음)</span>
      <table class="data-tbl compact">
        <thead><tr><th>항목</th><th>다크패턴 예시</th><th>정직한 버전</th></tr></thead>
        <tbody>
          <tr><td><b>초기 상태</b></td><td>이미 체크됨</td><td>비어 있음</td></tr>
          <tr><td><b>글씨</b></td><td>작고 흐림</td><td>본문과 같은 크기</td></tr>
          <tr><td><b>고지 내용</b></td><td>“서비스 개선 및 제휴사 제공”</td><td>무엇을 · 언제까지 · 끄는 법</td></tr>
          <tr><td><b>결과</b></td><td>‘계속’만 눌러도 동의</td><td>직접 체크한 사람만 동의</td></tr>
        </tbody>
      </table>
    </div>
    <div class="dp-right">
      <div class="phone-frame sm"><img src="../screenshots/dark-pattern.png" alt="다크패턴 비교 화면"/></div>
    </div>
  </div>
</div>
{slide_footer(idx, tot, "app/lib/features/stage/dark_pattern_scene.dart · docs/store/store.html")}""",
    },
    # 9. Notify Part 2: W16 Launch & Promotion Plan (1 Page)
    {
        "dark": False,
        "notes": (
            "[4:30–5:00 알리기: W16 출시·홍보 계획 1장]\n"
            "16주 강의에서 다룬 출시·홍보 계획 1장입니다. 실제 스토어 등록은 아니며 수업용 가상 계획입니다. "
            "앱 이름은 24자, 부제는 21자, 짧은 설명은 52자로 Apple과 Google 글자 수 제한 안에 맞췄습니다. "
            "스크린샷 3장은 각각 가치, 핵심 기능, 전체 흐름을 보여 줍니다. "
            "캠페인은 T-7 준비, D-day 대학 커뮤니티 출시, D+14 지표 기반 개선으로 잡았고, 첫 심사 완료율과 7일 재도전율 2가지를 측정합니다. "
            "딥링크는 기존 go_router의 /skill/:skillId 경로를 활용해 설계하되, 현재 등록된 scheme은 login-callback뿐이므로 추후 확장 계획으로 둡니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("4. 알리기 · W16", "4:30–5:00", "출시 · 홍보 계획 1장 (ASO · 캠페인 · 지표 · 딥링크)")}
<div class="w16-grid">
  <div class="col">
    <div class="card">
      <span class="kicker">스토어 등록정보 (글자 수 제한 준수)</span>
      <dl class="kv compact">
        <div><dt>한 줄 소개</dt><dd><b>“다 읽었나요? 이제 설명해 보세요.”</b></dd></div>
        <div><dt>앱 이름</dt><dd><code>Self-Infinity: 설명하는 시험공부</code> <span class="cnt">24 / 30자</span></dd></div>
        <div><dt>부제</dt><dd><code>시험 전에 막히는 곳을 찾는 AI 질문</code> <span class="cnt">21 / 30자</span></dd></div>
        <div><dt>짧은 설명</dt><dd>읽은 내용을 내 말로 설명하면 AI가 빈 곳을 되물어요. 통과한 주제는 나무에서 금색이 돼요. <span class="cnt">52 / 80자</span></dd></div>
      </dl>
    </div>
    <div class="card">
      <span class="kicker">캠페인 · 측정 지표 2개 · 딥링크 · 하지 않을 것</span>
      <table class="data-tbl compact">
        <tbody>
          <tr><td><b>T-7 · D-day · D+14</b></td><td>HTTP 허용 끄기 점검 → 시험 기간 대학 커뮤니티 홍보 → 2개 지표로 막힌 화면 1곳 개선</td></tr>
          <tr><td><b>지표 ① 활성화</b></td><td><b>첫 심사 완료율</b> = 가입 후 심사 1번 완료자 / 전체 가입자 (서버 심사 기록으로 집계)</td></tr>
          <tr><td><b>지표 ② 유지</b></td><td><b>7일 재도전율</b> = 판정 후 7일 내 재도전·다음 노드 시작자 / 판정 받은 사람</td></tr>
          <tr><td><b>딥링크 1줄</b></td><td><code>selfinfinity://skill/&#123;id&#125;</code> → <code>go_router</code> <code>/skill/:skillId</code> (미설치 시 웹, 오류 시 <code>NotFound</code>/<code>ErrorView</code>) · <i>현재는 login-callback만 등록됨</i></td></tr>
          <tr><td><b>하지 않을 것</b></td><td><b>동의 상자 미리 체크 금지</b> — 설정의 다크패턴 비교(‘미리 체크된 선택’) 원칙 유지</td></tr>
        </tbody>
      </table>
    </div>
  </div>
  <div class="card w16-shots-card">
    <span class="kicker">스토어 스크린샷 3장 (데모 데이터 · docs/store/screenshot-1~3.png)</span>
    <div class="store-trio">
      <figure><img src="../store/screenshot-1.png" alt="스크린샷 1"/><figcaption>1 · 가치</figcaption></figure>
      <figure><img src="../store/screenshot-2.png" alt="스크린샷 2"/><figcaption>2 · 핵심</figcaption></figure>
      <figure><img src="../store/screenshot-3.png" alt="스크린샷 3"/><figcaption>3 · 흐름</figcaption></figure>
    </div>
    <p class="muted-note">수업용 가상 페이지(실제 스토어 등록 아님 · 별점/리뷰/다운로드 수 없음)</p>
  </div>
</div>
{slide_footer(idx, tot, "docs/store/store.html · docs/presentation-outline.md (W16 출시·홍보 계획)")}""",
    },
    # 10. Learned: Verification, Judgment Shifts, AI Collaboration
    {
        "dark": False,
        "notes": (
            "[5:00–5:45 배운 것: 검증 결과 · 판단 변화 · AI 협업]\n"
            "마지막으로 검증 결과와 배운 점입니다. 최종적으로 Flutter 테스트 1,194개, 서버 pytest 1,467개가 모두 통과했고, 백엔드 심사 정확도 평가에서도 150회 중 145회 일치했습니다. "
            "개발하면서 판단이 바뀐 순간들이 있었습니다. 데스크톱 기준으로 보던 화면을 360×780 휴대폰 기준으로 바꾸면서 UI 겹침과 한국어 단어 중간 줄바꿈을 바로잡았고, "
            "노드가 너무 많을 때 통째로 지우는 대신 제자리 묶기를 택해 사용자 기록을 지켰습니다. "
            "AI 협업에서도 제안을 그대로 쓰지 않고, 토스트가 버튼을 가려 카드 내부 문구로 고치거나 데이터 삭제 안을 버리는 식으로 검증 후 선택했습니다."
        ),
        "body": lambda idx, tot: f"""
{slide_header("5. 배운 것", "5:00–5:45", "검증 결과 · 달라진 판단 · AI 협업(받아들임 / 고침 / 버림)")}
<div class="stats-banner">
  <div><strong>1,194</strong><span>Flutter 위젯·단위 테스트 통과 (0 실패)</span></div>
  <div><strong>1,467</strong><span>FastAPI 서버 pytest 통과 (0 실패)</span></div>
  <div><strong>145 / 150</strong><span>심사 AI 50시나리오 × 3회 평가 (96.7%)</span></div>
  <div><strong>0건</strong><span><code>flutter analyze</code> · 360×780/200% 오버플로우</span></div>
</div>
<div class="grid-2-even" style="margin-top:24px">
  <div class="card">
    <span class="kicker">달라진 판단 (git log 근거)</span>
    <table class="data-tbl compact">
      <thead><tr><th>전</th><th>후</th><th>커밋</th></tr></thead>
      <tbody>
        <tr><td>넓은 화면 기준 확인</td><td><b>360×780</b> 휴대폰 기준 우선 · 한국어 <code>keepAll</code></td><td><code>de22aac</code> · <code>c012c00</code></td></tr>
        <tr><td>하위 노드 과다 시 삭제</td><td>지우지 않고 <b>제자리 묶기</b></td><td><code>850e610</code></td></tr>
        <tr><td>중국어 메뉴 ‘暗黑模式’</td><td>다크모드 오해 방지 → <b>欺骗性设计示例</b></td><td><code>34711ab</code></td></tr>
        <tr><td>심사 결과만 표시</td><td>판정 카드 하단 <b>AI 주의 문구</b> 명시</td><td><code>7774d97</code></td></tr>
      </tbody>
    </table>
  </div>
  <div class="card">
    <span class="kicker">AI 협업 기록 (받아들임 / 고침 / 버림)</span>
    <table class="data-tbl compact">
      <thead><tr><th>작업</th><th>받아들임</th><th>고침 / 버림</th></tr></thead>
      <tbody>
        <tr><td><b>다크패턴</b><br><code>dce95cd</code></td><td>미리 체크된 선택 · 별도 페이지</td><td>토스트→카드 안 글로 고침 · 실제 가입창 적용 버림</td></tr>
        <tr><td><b>AI 안내</b><br><code>7774d97</code></td><td>카드 하단 흐린 한 줄</td><td>360×780 줄바꿈 확인 · 배너/상자 추가 버림</td></tr>
        <tr><td><b>3개 언어</b><br><code>54ad21c</code></td><td>같은 테스트로 세 언어 캡처</td><td>전각 괄호 공백 고침 · curl 기록 번역 버림</td></tr>
        <tr><td><b>앱 아이콘</b><br><code>21d8454</code></td><td>스토어 SVG 그대로 사용</td><td>파비콘 선 굵기 보정 · 단색 아이콘 버림</td></tr>
      </tbody>
    </table>
  </div>
</div>
{slide_footer(idx, tot, "AGENTS.md 규칙 준수 · 모든 커밋 마지막 줄 AI 협업 기록")}""",
    },
    # 11. Closing
    {
        "dark": True,
        "notes": (
            "[5:45–6:00 마무리]\n"
            "정리하면, Self-Infinity는 AI가 대신 답을 써 주는 앱이 아니라 사용자가 자기 말로 설명해 이해를 확인하는 앱입니다. "
            "실제 앱 출시까지는 아직 해야 할 일이 많지만, 이번 학기를 통해 개인정보·권한·접근성·AI 고지 같은 컴플라이언스가 "
            "기능 개발만큼 똑같이 중요하다는 걸 배웠습니다. 남은 실기기 테스트와 출시 과제까지 차근차근 채워 나가겠습니다. 감사합니다."
        ),
        "body": lambda idx, tot: f"""
<div class="closing-wrap">
  <div class="closing-top">{ICON_SVG}</div>
  <h1 class="closing-q serif">“다 읽었나요?<br>이제 설명해 보세요.”</h1>
  <p class="closing-sub">Self-Infinity — 내 말로 설명해야 통과하는 공부 앱</p>
  <div class="closing-takeaway">
    <span>발표 마무리</span>
    <p>“실제 앱 출시까지는 아직 해야 할 일이 많습니다.<br>개인정보·권한·접근성·AI 고지 같은 컴플라이언스도 기능만큼 중요하다는 걸 배웠습니다.”</p>
  </div>
  <div class="closing-checks">
    <span>✓ Flutter Analyze · 1,194 Tests</span>
    <span>✓ FastAPI 1,467 Pytest</span>
    <span>✓ Web Build Pass</span>
    <span>✓ 실기기 설치 사진 · 30s 데모 · 사용자 리뷰 3건 반영</span>
  </div>
</div>
{slide_footer(idx, tot, "감사합니다 · Self-Infinity (GAI3008-01 기말 프로젝트)", dark=True)}""",
    },
]


CSS = """
@font-face{font-family:IS;src:url(../store/fonts/InfinitySans-Regular.ttf);font-weight:400;unicode-range:U+0000-02FF,U+2000-206F}
@font-face{font-family:IS;src:url(../store/fonts/InfinitySans-Medium.ttf);font-weight:500;unicode-range:U+0000-02FF,U+2000-206F}
@font-face{font-family:IS;src:url(../store/fonts/InfinitySans-SemiBold.ttf);font-weight:600;unicode-range:U+0000-02FF,U+2000-206F}
@font-face{font-family:ISK;src:url(../store/fonts/InfinitySansKR-Regular.ttf);font-weight:400}
@font-face{font-family:ISK;src:url(../store/fonts/InfinitySansKR-SemiBold.ttf);font-weight:600}
@font-face{font-family:SerifL;src:url(../store/fonts/InstrumentSerif-Regular.ttf);unicode-range:U+0000-02FF,U+2010-206F}
@font-face{font-family:SerifK;src:url(../store/fonts/NotoSerifKR-Medium.ttf)}

:root{
  --bg:#F5F5F1; --surface:#FBFBF8; --high:#EBEBE6; --line:#DEDED8; --line2:#C6C6BF;
  --ink:#151514; --ink2:#565651; --ink3:#696963;
  --night:#1A1A19; --night2:#262623; --nightText:#EEEEE9;
  --ember:#F0B23E; --amber:#8A5B0C; --amberSoft:#F5E6C3;
  --danger:#A23B2C; --dangerSoft:#FBF1EE;
}
@page{ size:1920px 1080px; margin:0; }
*{ box-sizing:border-box; margin:0; padding:0; }
html,body{
  background:var(--bg); color:var(--ink);
  font-family:IS,ISK,"Apple SD Gothic Neo",sans-serif;
  word-break:keep-all; overflow-wrap:break-word;
  -webkit-font-smoothing:antialiased;
}
.serif{ font-family:SerifL,SerifK,serif; font-weight:400; }
code{
  font-family:"SFMono-Regular",Menlo,monospace; font-size:0.9em;
  background:#ECECE6; padding:2px 7px; border-radius:6px; color:#2B2B28;
}
.slide{
  width:1920px; height:1080px; overflow:hidden; position:relative;
  padding:52px 72px 78px; display:flex; flex-direction:column;
  background:var(--bg); page-break-after:always; break-after:page;
}
.slide:last-child{ page-break-after:auto; break-after:auto; }
.slide.dark{ background:var(--night); color:var(--nightText); }

/* Header & Footer */
.hdr{
  display:flex; align-items:baseline; gap:24px;
  border-bottom:1.5px solid var(--line); padding-bottom:18px; margin-bottom:28px;
}
.hdr-left{ display:flex; align-items:center; gap:10px; flex-shrink:0; }
.tag{
  font-size:16px; font-weight:600; color:var(--amber); background:var(--amberSoft);
  padding:5px 14px; border-radius:999px;
}
.time{
  font-size:16px; font-weight:600; color:var(--ink2); background:var(--high);
  padding:5px 12px; border-radius:999px;
}
.hdr h1{ font-size:38px; font-weight:600; letter-spacing:-0.6px; flex:1; }
.hdr-brand{ font-size:18px; font-weight:600; color:var(--ink3); }

.ftr{
  position:absolute; left:72px; right:72px; bottom:28px;
  display:flex; justify-content:space-between; align-items:center;
  font-size:15px; color:var(--ink3); border-top:1px solid var(--line); padding-top:12px;
}
.ftr.dark{ color:#9B9B93; border-top-color:#32322E; }

/* Cards & Common */
.card{
  background:var(--surface); border:1.5px solid var(--line); border-radius:22px;
  padding:26px 30px;
}
.card.warn-soft{ background:#FDF8EA; border-color:var(--ember); }
.card.dark-mini{
  background:var(--night); color:var(--nightText); border-color:var(--night);
  display:flex; justify-content:space-between; align-items:center; padding:20px 26px;
}
.card.dark-mini span{ color:var(--ember); font-size:15px; font-weight:600; }
.card.dark-mini b{ font-size:17px; font-weight:500; }
.card.dark-mini code{ background:#2F2F2B; color:#EEEEE9; }
.kicker{
  display:inline-block; font-size:14px; font-weight:600; color:var(--amber);
  letter-spacing:0.2px; margin-bottom:10px;
}
.card h2{ font-size:28px; font-weight:600; margin-bottom:12px; }
.card h3{ font-size:22px; font-weight:600; margin-bottom:8px; }
.card p{ font-size:19px; line-height:1.55; color:var(--ink2); }
.card p b{ color:var(--ink); }

.todo-box{
  border:2px dashed var(--danger); background:var(--dangerSoft); color:var(--danger);
  border-radius:18px; padding:18px 24px;
}
.todo-box.compact{ padding:14px 18px; margin-top:14px; }
.todo-tag{ display:block; font-size:14px; font-weight:600; margin-bottom:6px; }
.todo-box p{ font-size:18px; font-weight:600; color:var(--danger); line-height:1.45; }
.todo-box small{ display:block; font-size:15px; color:var(--ink2); margin-top:6px; }

.clean-list{ list-style:none; display:flex; flex-direction:column; gap:10px; }
.clean-list li{
  font-size:18px; line-height:1.5; color:var(--ink2); padding-left:20px; position:relative;
}
.clean-list li::before{
  content:"·"; position:absolute; left:4px; top:0; font-weight:600; color:var(--amber); font-size:22px;
}
.clean-list li b{ color:var(--ink); }

/* Phone frames (exact 360:780 = 6:13 ratio) */
.phone-frame{
  border:6px solid var(--night); border-radius:30px; overflow:hidden;
  background:var(--night); box-shadow:0 14px 36px rgba(21,21,20,.14);
}
.phone-frame img{ display:block; width:100%; height:auto; }
.phone-frame.cover-phone{ width:360px; border-color:#343430; border-width:8px; border-radius:38px; }
.phone-frame.md{ width:256px; border-radius:28px; }
.phone-frame.sm{ width:222px; border-radius:24px; border-width:5px; }
.phone-frame.xs{ width:176px; border-radius:20px; border-width:4px; }

/* Slide 1: Cover */
.cover-wrap{ display:grid; grid-template-columns:1fr 460px; gap:64px; align-items:center; flex:1; }
.cover-top{ display:flex; align-items:center; gap:24px; margin-bottom:32px; }
.cover-badges{ display:flex; gap:12px; flex-wrap:wrap; }
.pill-dark{
  background:#2B2B28; color:#EEEEE9; border:1px solid #3D3D38;
  padding:8px 18px; border-radius:999px; font-size:17px; font-weight:500;
}
.pill-gold{
  background:rgba(240,178,62,.16); color:var(--ember); border:1px solid rgba(240,178,62,.45);
  padding:8px 18px; border-radius:999px; font-size:17px; font-weight:600;
}
.cover-title{ font-size:92px; line-height:1.05; color:#FFFFFF; letter-spacing:-1.5px; }
.cover-sub{ font-size:36px; font-weight:600; color:var(--ember); margin-top:16px; }
.cover-desc{ font-size:23px; line-height:1.6; color:#C9C9C0; margin-top:20px; }
.cover-toc{
  display:grid; grid-template-columns:repeat(5,1fr); gap:14px; margin-top:44px;
}
.cover-toc div{
  background:#242421; border:1px solid #353530; border-radius:16px; padding:16px 18px;
}
.cover-toc span{ display:block; font-size:14px; color:var(--ember); font-weight:600; }
.cover-toc b{ display:block; font-size:20px; color:#EEEEE9; margin-top:6px; }
.cover-right{ display:flex; flex-direction:column; align-items:center; }
.phone-cap{ font-size:15px; color:#9B9B93; margin-top:14px; }

/* Slide 2: Problem */
.grid-2-prob{ display:grid; grid-template-columns:1fr 780px; gap:36px; flex:1; align-items:stretch; }
.col{ display:flex; flex-direction:column; gap:20px; }
.hero-quote{ background:var(--night); color:var(--nightText); border-color:var(--night); padding:28px 34px; }
.hero-quote .kicker{ color:var(--ember); }
.big-quote{ font-size:38px; line-height:1.35; color:#FFFFFF !important; }
.kv{ display:flex; flex-direction:column; gap:14px; }
.kv > div{ display:grid; grid-template-columns:120px 1fr; gap:16px; align-items:baseline; }
.kv dt{ font-size:18px; font-weight:600; color:var(--amber); }
.kv dd{ font-size:20px; line-height:1.45; color:var(--ink); }
.kv.compact{ gap:10px; }
.kv.compact > div{ grid-template-columns:108px 1fr; }
.kv.compact dd{ font-size:18px; }
.right-phones{ justify-content:center; }
.mini-trio{ display:grid; grid-template-columns:repeat(3,1fr); gap:20px; }
.mini-shot{
  background:var(--surface); border:1.5px solid var(--line); border-radius:22px;
  padding:20px 16px; display:flex; flex-direction:column; align-items:center; text-align:center;
}
.mini-shot figcaption{ margin-top:14px; }
.mini-shot b{ display:block; font-size:19px; color:var(--ink); }
.mini-shot span{ display:block; font-size:15px; color:var(--ink3); margin-top:2px; }

/* Slide 3: Delta */
.delta-layout{ display:grid; grid-template-columns:520px 52px 1fr; gap:20px; flex:1; align-items:center; }
.delta-mid{ height:100%; display:flex; flex-direction:column; justify-content:center; }
.delta-fin{ height:100%; display:flex; flex-direction:column; justify-content:center; }
.delta-arrow{ text-align:center; font-size:44px; font-weight:600; color:var(--amber); }

/* Tables */
.data-tbl{ width:100%; border-collapse:collapse; }
.data-tbl th{
  text-align:left; font-size:15px; font-weight:600; color:var(--ink3);
  border-bottom:1.5px solid var(--line2); padding:8px 10px;
}
.data-tbl td{
  font-size:17px; line-height:1.45; color:var(--ink);
  border-bottom:1px solid var(--line); padding:11px 10px; vertical-align:top;
}
.data-tbl.compact td{ font-size:16px; padding:9px 8px; }
.data-tbl tr:last-child td{ border-bottom:none; }
.blank-cell{ color:var(--danger) !important; font-weight:600; background:var(--dangerSoft); }

/* Slide 4: Architecture */
.arch-layout{ display:grid; grid-template-columns:1030px 1fr; gap:32px; flex:1; align-items:center; }
.arch-svg-box{ height:680px; display:flex; align-items:center; }
.arch-side{ display:flex; flex-direction:column; gap:18px; }

/* Slide 5: Data Flow & States */
.flow-strip{
  display:flex; align-items:center; gap:12px; margin-bottom:24px;
}
.flow-step{
  flex:1; background:var(--surface); border:1.5px solid var(--line); border-radius:18px;
  padding:16px 18px;
}
.flow-step.gold{ background:#FDF8EA; border-color:var(--ember); }
.flow-step span{ display:block; font-size:14px; font-weight:600; color:var(--amber); }
.flow-step b{ display:block; font-size:21px; color:var(--ink); margin-top:4px; }
.flow-step small{ display:block; font-size:15px; color:var(--ink2); margin-top:3px; }
.flow-arr{ font-size:26px; font-weight:600; color:var(--ink3); flex-shrink:0; }
.tech-states-grid{ display:grid; grid-template-columns:1fr 820px; gap:26px; flex:1; align-items:stretch; }
.states-row{ display:grid; grid-template-columns:repeat(4,1fr); gap:14px; margin-top:10px; }
.states-row figure{ display:flex; flex-direction:column; align-items:center; }
.states-row figcaption{ font-size:17px; font-weight:600; color:var(--ink); margin-top:10px; }

/* Slide 6: Demo 5 Screens */
.screens-bar{ display:flex; align-items:center; gap:12px; margin-bottom:24px; }
.screens-bar > span{ font-size:24px; color:var(--ink3); font-weight:600; }
.sc-pill{
  flex:1; background:var(--surface); border:1.5px solid var(--line); border-radius:16px;
  padding:12px 16px;
}
.sc-pill.active{ background:#FDF8EA; border-color:var(--ember); }
.sc-pill b{ display:block; font-size:19px; color:var(--ink); }
.sc-pill span{ display:block; font-size:15px; color:var(--ink2); margin-top:2px; }
.demo-grid{ display:grid; grid-template-columns:920px 1fr; gap:34px; flex:1; align-items:center; }
.demo-phones{ display:grid; grid-template-columns:repeat(3,1fr); gap:24px; }
.demo-shot{ display:flex; flex-direction:column; align-items:center; text-align:center; }
.demo-shot figcaption{ margin-top:12px; }
.demo-shot b{ display:block; font-size:19px; color:var(--ink); }
.demo-shot span{ display:block; font-size:15px; color:var(--ink3); }
.demo-metrics{ display:flex; flex-direction:column; gap:22px; }
.metric-cards{ display:grid; grid-template-columns:repeat(3,1fr); gap:16px; margin:10px 0 12px; }
.metric-cards div{ border-top:2px solid var(--line2); padding-top:12px; }
.metric-cards strong{ font-family:SerifL,SerifK,serif; font-size:46px; font-weight:400; color:var(--ink); display:block; line-height:1.1; }
.metric-cards span{ font-size:15px; color:var(--ink2); display:block; margin-top:4px; }
.muted-note{ font-size:15px !important; color:var(--ink3) !important; margin-top:8px; }

/* Slide 7: Animation & Write */
.grid-2-even{ display:grid; grid-template-columns:1fr 1fr; gap:28px; flex:1; align-items:stretch; }
.lead-p{ font-size:22px !important; line-height:1.5 !important; color:var(--ink) !important; margin-bottom:20px; }
.rule-list{ display:flex; flex-direction:column; gap:14px; margin-bottom:22px; }
.rule-list div{ background:var(--bg); border-radius:14px; padding:14px 18px; }
.rule-list b{ display:block; font-size:18px; color:var(--ink); margin-bottom:3px; }
.rule-list span{ font-size:17px; color:var(--ink2); }
.code-pill{ font-size:16px; color:var(--ink2); }
.write-trio{ display:grid; grid-template-columns:repeat(3,1fr); gap:18px; margin-top:8px; }
.write-trio figure{ display:flex; flex-direction:column; align-items:center; }
.write-trio figcaption{ font-size:17px; font-weight:600; margin-top:10px; }
.terminal-box{
  margin-top:18px; background:var(--night); color:var(--nightText);
  border-radius:14px; padding:14px 18px;
}
.terminal-box code{ background:transparent; color:var(--ember); padding:0; display:block; font-size:15px; }
.terminal-box span{ display:block; font-size:14px; color:#C6C6BF; margin-top:4px; }

/* Slide 8: Notify 1 */
.grid-2-notify{ display:grid; grid-template-columns:760px 1fr; gap:28px; flex:1; align-items:stretch; }
.dark-pattern-card{ display:grid; grid-template-columns:1fr 240px; gap:22px; align-items:center; }
.dp-right{ display:flex; justify-content:center; }

/* Slide 9: W16 */
.w16-grid{ display:grid; grid-template-columns:1fr 700px; gap:28px; flex:1; align-items:stretch; }
.cnt{ font-size:14px; font-weight:600; color:var(--amber); background:var(--amberSoft); padding:2px 8px; border-radius:999px; margin-left:6px; }
.w16-shots-card{ display:flex; flex-direction:column; justify-content:space-between; }
.store-trio{ display:grid; grid-template-columns:repeat(3,1fr); gap:16px; margin-top:8px; }
.store-trio figure{ display:flex; flex-direction:column; align-items:center; }
.store-trio img{ width:100%; border-radius:14px; border:1px solid var(--line); }
.store-trio figcaption{ font-size:16px; font-weight:600; color:var(--ink); margin-top:8px; }

/* Slide 10: Learned */
.stats-banner{
  display:grid; grid-template-columns:repeat(4,1fr); gap:20px;
  background:var(--night); color:var(--nightText); border-radius:20px; padding:22px 28px;
}
.stats-banner strong{
  font-family:SerifL,SerifK,serif; font-size:52px; font-weight:400; color:var(--ember);
  display:block; line-height:1.05;
}
.stats-banner span{ font-size:16px; color:#D5D5CC; display:block; margin-top:6px; }
.stats-banner code{ background:#2F2F2B; color:#EEEEE9; }

/* Slide 11: Closing */
.closing-wrap{
  flex:1; display:flex; flex-direction:column; align-items:center; justify-content:center;
  text-align:center; padding-bottom:24px;
}
.closing-q{ font-size:84px; line-height:1.2; color:#FFFFFF; margin-top:26px; }
.closing-sub{ font-size:28px; color:var(--ember); font-weight:600; margin-top:20px; }
.closing-takeaway{
  margin-top:34px; border:1.5px solid rgba(240,178,62,.45); background:rgba(240,178,62,.09);
  border-radius:18px; padding:20px 36px; max-width:1040px;
}
.closing-takeaway span{ display:block; font-size:15px; font-weight:600; color:var(--ember); margin-bottom:8px; }
.closing-takeaway p{ font-size:21px; line-height:1.5; color:#EEEEE9; }
.closing-checks{
  display:flex; gap:18px; flex-wrap:wrap; justify-content:center; margin-top:34px;
}
.closing-checks span{
  background:#252522; border:1px solid #3A3A35; color:#D5D5CC;
  padding:10px 18px; border-radius:999px; font-size:16px;
}
"""


def render_html(slides_html: str) -> str:
    return f"""<!DOCTYPE html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>Self-Infinity 기말 발표 (GAI3008-01)</title>
<style>{CSS}</style>
</head>
<body>
{slides_html}
</body>
</html>"""


def run_chrome(args: list[str]) -> subprocess.CompletedProcess[str]:
    with tempfile.TemporaryDirectory() as tmp:
        return subprocess.run(
            [
                CHROME,
                "--headless=new",
                "--disable-gpu",
                "--hide-scrollbars",
                "--allow-file-access-from-files",
                "--no-first-run",
                f"--user-data-dir={tmp}",
                "--virtual-time-budget=8000",
                *args,
            ],
            capture_output=True,
            text=True,
            timeout=120,
            check=True,
        )


PROBE_SCRIPT = """<script>
addEventListener('load', async () => {
  await document.fonts.ready;
  const bad = [];
  document.querySelectorAll('.slide').forEach((s, idx) => {
    const sr = s.getBoundingClientRect();
    if (s.scrollHeight > s.clientHeight + 2) {
      bad.push(`slide ${idx+1} scrollHeight ${s.scrollHeight} > ${s.clientHeight}`);
    }
    s.querySelectorAll('h1,h2,h3,p,dd,dt,td,th,li,b,span,small,figure').forEach(el => {
      const r = el.getBoundingClientRect();
      if (r.width === 0 || r.height === 0) return;
      if (r.right > sr.right + 2 || r.bottom > sr.bottom + 2) {
        bad.push(`slide ${idx+1} ${el.tagName}: "${el.textContent.trim().slice(0,25)}"`);
      }
      if (el.scrollWidth > el.clientWidth + 2 && getComputedStyle(el).display !== 'inline') {
        bad.push(`slide ${idx+1} scrollW ${el.tagName}: "${el.textContent.trim().slice(0,25)}"`);
      }
    });
  });
  const loaded = [...document.fonts].filter(f => f.status === 'loaded').length;
  document.title = 'PROBE ' + loaded + '/' + document.fonts.size + ' ' + JSON.stringify(bad);
});
</script>"""


def main() -> None:
    total = len(SLIDES)
    sections = []
    for idx, slide in enumerate(SLIDES, start=1):
        cls = "slide dark" if slide["dark"] else "slide"
        sections.append(f'<section class="{cls}">\n{slide["body"](idx, total)}\n</section>')

    full_html = render_html("\n".join(sections))
    html_path = HERE / "slides.html"
    html_path.write_text(full_html, encoding="utf-8")

    # 1. Probe overflow and font loading across all 11 slides
    probe_path = HERE / "_probe.html"
    probe_path.write_text(full_html.replace("</body>", PROBE_SCRIPT + "\n</body>"), encoding="utf-8")
    try:
        dom = run_chrome(["--window-size=1920,1080", "--dump-dom", f"file://{probe_path}"]).stdout
    finally:
        probe_path.unlink(missing_ok=True)
    m = re.search(r"<title>(PROBE [^<]*)</title>", dom)
    probe_info = m.group(1) if m else "no probe"
    print("Probe:", probe_info)
    if m:
        issues = json.loads(probe_info.split(" ", 2)[2])
        if issues:
            raise RuntimeError(f"Slide layout overflow detected: {issues}")

    # 2. Export PDF directly from Chrome
    pdf_path = HERE / "self-infinity-final.pdf"
    run_chrome([
        "--window-size=1920,1080",
        "--print-to-pdf-no-header",
        f"--print-to-pdf={pdf_path}",
        f"file://{html_path}",
    ])
    pdf_pages = len(pypdf.PdfReader(str(pdf_path)).pages)
    print(f"PDF: {pdf_path} ({pdf_pages} pages, {pdf_path.stat().st_size // 1024} KB)")
    if pdf_pages != total:
        raise RuntimeError(f"Expected {total} PDF pages, got {pdf_pages}")

    # 3. Render each slide individually at 1.5x (2880x1620) and build PPTX with speaker notes
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    prs = Presentation()
    prs.slide_width = Inches(13.333333)
    prs.slide_height = Inches(7.5)
    blank_layout = prs.slide_layouts[6]

    for idx, slide in enumerate(SLIDES, start=1):
        cls = "slide dark" if slide["dark"] else "slide"
        single_html = render_html(f'<section class="{cls}">\n{slide["body"](idx, total)}\n</section>')
        single_path = HERE / f"_slide_{idx:02d}.html"
        png_path = PREVIEW_DIR / f"slide-{idx:02d}.png"
        jpg_path = PREVIEW_DIR / f"slide-{idx:02d}.jpg"
        single_path.write_text(single_html, encoding="utf-8")
        try:
            run_chrome([
                "--window-size=1920,1080",
                "--force-device-scale-factor=1.5",
                f"--screenshot={png_path}",
                f"file://{single_path}",
            ])
        finally:
            single_path.unlink(missing_ok=True)

        # Save compressed high-quality JPEG so PPTX stays crisp and lightweight
        with Image.open(png_path) as im:
            im.convert("RGB").save(jpg_path, "JPEG", quality=92, optimize=True)

        s = prs.slides.add_slide(blank_layout)
        s.shapes.add_picture(str(jpg_path), Inches(0), Inches(0), width=prs.slide_width, height=prs.slide_height)
        s.notes_slide.notes_text_frame.text = slide["notes"]

    pptx_path = HERE / "self-infinity-final.pptx"
    prs.save(str(pptx_path))
    print(f"PPTX: {pptx_path} ({len(prs.slides)} slides, {pptx_path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
