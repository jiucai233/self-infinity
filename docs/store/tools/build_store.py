import os, sys, html
here = os.path.dirname(os.path.abspath(__file__)); out = os.path.dirname(here)
sys.path.insert(0, here)
import store_copy as c
e = html.escape
FONTS = """
@font-face{font-family:IS;src:url(fonts/InfinitySans-Regular.ttf);font-weight:400;unicode-range:U+0000-02FF,U+2000-206F}
@font-face{font-family:IS;src:url(fonts/InfinitySans-SemiBold.ttf);font-weight:600;unicode-range:U+0000-02FF,U+2000-206F}
@font-face{font-family:ISK;src:url(fonts/InfinitySansKR-Regular.ttf);font-weight:400}
@font-face{font-family:ISK;src:url(fonts/InfinitySansKR-SemiBold.ttf);font-weight:600}
@font-face{font-family:SerifL;src:url(fonts/InstrumentSerif-Regular.ttf);unicode-range:U+0000-02FF,U+2010-206F}
@font-face{font-family:SerifK;src:url(fonts/NotoSerifKR-Medium.ttf)}
:root{--canvas:#E6E6E1;--bg:#F5F5F1;--side:#EEEEE9;--surface:#FBFBF8;--high:#EBEBE6;--line:#DEDED8;--line2:#C6C6BF;
--ink:#151514;--ink2:#565651;--ink3:#696963;--amber:#8A5B0C;--amberSoft:#F5E6C3;--night:#1A1A19;--ember:#F0B23E;--nightText:#EEEEE9;--danger:#A23B2C}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:IS,ISK,"Apple SD Gothic Neo",sans-serif;color:var(--ink);background:var(--canvas);word-break:keep-all;overflow-wrap:break-word;line-height:1.6;-webkit-font-smoothing:antialiased}
.serif{font-family:SerifL,SerifK,serif;font-weight:400}
"""
ICON = """<svg viewBox="0 0 120 120" width="{w}" height="{w}" aria-label="앱 아이콘" role="img"><rect width="120" height="120" rx="28" fill="#1A1A19"/>
<g stroke="#8E8E87" stroke-width="1.6" fill="none" opacity=".8"><path d="M60 62L34 42M60 62L88 38M60 62L40 90M60 62L86 86M34 42L22 58M88 38L98 54"/></g>
<g fill="#8E8E87"><circle cx="34" cy="42" r="3.4"/><circle cx="22" cy="58" r="2.6"/><circle cx="98" cy="54" r="2.6"/><circle cx="40" cy="90" r="3"/></g>
<circle cx="88" cy="38" r="13" fill="#F0B23E" opacity=".22"/><circle cx="88" cy="38" r="6.5" fill="#F0B23E"/><circle cx="86" cy="86" r="10" fill="#F0B23E" opacity=".2"/><circle cx="86" cy="86" r="5" fill="#F0B23E"/>
<path d="M60 48l3.4 10.6L74 62l-10.6 3.4L60 76l-3.4-10.6L46 62l10.6-3.4z" fill="#EEEEE9"/></svg>"""

def shot(i, s, big):
    f, role, cap, alt = s
    return f'''<figure class="shot {'big' if big else 'small'}"><figcaption><span class="role">{i} · {e(role)}</span><b class="serif">{e(cap)}</b></figcaption>
<div class="phone"><img src="img/{f}.png" alt="{e(alt)}"></div></figure>'''

long = "".join((f"<h3>{e(h)}</h3>" if h else "") + "".join(f'<p class="{"li dot" if l[0]=="·" else "li" if l[0] in "12345" and l[1]=="." else ""}">{e(l)}</p>' for l in ls) for h, ls in c.LONG)
safety = "".join(f'<div class="row"><dt>{e(k)}</dt><dd{" class=blankish" if v=="정해지지 않음" else ""}>{e(v)}</dd></div>' for k, v in c.SAFETY)

page = f"""<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Self-Infinity 가상 스토어 페이지 (수업용)</title><style>{FONTS}
body{{font-size:17px}}
.wrap{{width:1440px;margin:0 auto;padding:0 56px 56px}}
.notice{{background:var(--night);color:var(--nightText);text-align:center;padding:16px 24px;font-weight:600;font-size:20px;margin:0 -56px 40px}}
.notice i{{font-style:normal;color:var(--ember)}}
header{{display:grid;grid-template-columns:148px 1fr 420px;gap:32px;align-items:center}}
h1{{font-size:46px;line-height:1.2;font-weight:600;letter-spacing:-.8px}}
.sub{{font-size:23px;color:var(--ink2);margin-top:6px}}
.short{{font-size:19px;margin-top:12px;text-wrap:balance}}
.meta{{display:grid;grid-template-columns:1fr 1fr;gap:1px;background:var(--line);border-radius:16px;overflow:hidden;border:1px solid var(--line)}}
.meta div{{background:var(--surface);padding:12px 18px}}
.meta span{{display:block;font-size:14px;color:var(--ink3)}}.meta b{{font-size:18px;font-weight:600}}
.claim{{background:var(--night);color:var(--nightText);border-radius:20px;margin-top:36px;padding:38px 44px;display:grid;grid-template-columns:520px 1fr;gap:48px;align-items:center}}
.claim .q{{font-size:50px;line-height:1.3;color:#fff;letter-spacing:-.5px}}
.claim dl{{display:grid;grid-template-columns:64px 1fr;gap:8px 16px;font-size:18px}}
.claim dt{{color:var(--ember);font-weight:600}}
h2{{font-size:24px;font-weight:600;margin:0 0 16px}}
.sec{{margin-top:44px}}
.shots{{display:grid;gap:24px}}.shots.a{{grid-template-columns:repeat(3,1fr)}}.shots.b{{grid-template-columns:repeat(5,1fr);gap:18px;margin-top:24px}}
.shot{{background:var(--bg);border-radius:20px;text-align:center;overflow:hidden;display:flex;flex-direction:column}}
.shot.big{{padding:28px 24px 0}}.shot.small{{padding:22px 10px 20px}}
figcaption{{display:flex;flex-direction:column;align-items:center}}
.role{{font-size:14px;font-weight:600;color:var(--amber);background:var(--amberSoft);border-radius:8px;padding:3px 12px}}
figcaption b{{display:block;text-wrap:balance;margin-top:12px;line-height:1.35}}
.big b{{font-size:27px;min-height:37px}}.small b{{font-size:20px;padding:0 8px;min-height:52px;display:flex;align-items:center;justify-content:center}}
.phone{{margin:18px auto 0;border:6px solid var(--night);border-radius:34px;overflow:hidden;background:var(--night);box-shadow:0 12px 36px rgba(21,21,20,.12)}}
.big .phone{{width:316px;border-bottom:0;border-radius:34px 34px 0 0;height:640px}}.small .phone{{width:218px;border-width:4px;border-radius:24px}}
.phone img{{display:block;width:100%}}
.fine{{font-size:14px;color:var(--ink3);margin-top:14px}}
.cols{{display:grid;grid-template-columns:1fr 1fr;gap:24px;align-items:start}}
.card{{background:var(--surface);border:1px solid var(--line);border-radius:20px;padding:30px 34px}}
.card+.card{{margin-top:24px}}
.card h3{{font-size:17px;font-weight:600;margin:22px 0 6px}}
.card p+p{{margin-top:8px}}.card p.li{{padding-left:19px;text-indent:-19px;margin-top:6px;text-wrap:pretty}}.card p.dot{{padding-left:9px;text-indent:-9px}}.card p{{text-wrap:pretty}}dd{{text-wrap:pretty}}
.ai{{border-color:var(--ember);background:#FDF8EA}}.ai b{{font-size:22px;font-weight:600;display:block}}
.nums{{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;margin:8px 0 12px}}
.nums div{{border-top:1px solid var(--line2);padding-top:10px}}.nums strong{{font-family:SerifL,SerifK,serif;font-weight:400;font-size:40px;line-height:1.1;display:block}}.nums span{{font-size:15px;color:var(--ink2);line-height:1.45;display:block;margin-top:4px}}
.blank{{display:block;border:1.5px dashed var(--danger);color:var(--danger);border-radius:12px;padding:10px 16px;margin-top:10px;font-weight:600;background:#FBF1EE}}
.blank small{{font-weight:400;display:block;font-size:14px;color:var(--ink2)}}
.safety{{columns:2;column-gap:56px}}.row{{break-inside:avoid;display:grid;grid-template-columns:124px 1fr;gap:18px;padding:12px 0;border-top:1px solid var(--line)}}
dt{{font-weight:600}}dd.blankish{{color:var(--danger);font-weight:600}}
footer{{margin-top:32px;border-top:1px solid var(--line2);padding-top:18px;font-size:14px;color:var(--ink3)}}
footer b{{color:var(--ink);font-weight:600}}
</style></head><body><div class="wrap">
<div class="notice"><i>수업용 가상 페이지</i> (실제 스토어 등록 아님)</div>
<header>{ICON.format(w=148)}<div><h1>{e(c.NAME)}</h1><p class="sub">{e(c.SUB)}</p><p class="short">{e(c.SHORT)}</p></div>
<div class="meta"><div><span>카테고리</span><b>교육</b></div><div><span>연령</span><b>만 14세 이상</b></div><div><span>버전</span><b>1.0.0</b></div><div><span>언어</span><b>한국어 · English · 中文</b></div></div></header>
<section class="claim"><p class="q serif">{e(c.CLAIM).replace("? ","?<br>")}</p><dl><dt>누구에게</dt><dd>{e(c.CLAIM_WHO)}에게</dd><dt>어디에서</dt><dd>{e(c.CLAIM_WHERE)}에서</dd><dt>어떻게</dt><dd>“{e(c.CLAIM)}”로</dd></dl></section>
<section class="sec"><h2>화면</h2><div class="shots a">{''.join(shot(i+1,s,True) for i,s in enumerate(c.SHOTS[:3]))}</div>
<div class="shots b">{''.join(shot(i+4,s,False) for i,s in enumerate(c.SHOTS[3:]))}</div>
<p class="fine">화면 8장은 실제 앱 코드로 그렸어요. 화면 속 과목, 답, 점수, AI의 말은 모두 미리 정한 데모 데이터이고 실제 사용자의 기록이 아니에요. 8번은 글자 크기 200%예요.</p></section>
<section class="sec cols"><div>
<div class="card"><h2>앱 소개</h2>{long}</div>
</div><div>
<div class="card ai"><b>{e(c.AI)}</b><p style="margin-top:8px">질문, 판정, 점수, 코스 구성은 모두 AI가 만들어요. 중요한 내용은 교재나 수업에서 다시 확인하세요.</p></div>
<div class="card"><h2>지금 있는 근거</h2>
<p><b style="font-weight:600">심사 AI 점검</b> · 우리가 만든 대화 50개 × 3번 = 150번 (2026-11-18, gpt-6-luna)</p>
<div class="nums"><div><strong>145/150</strong><span>우리가 정한 정답과 같은 판정</span></div><div><strong>2/72</strong><span>떨어져야 하는데 통과</span></div><div><strong>3/78</strong><span>통과해야 하는데 떨어짐</span></div></div>
<p style="font-size:15px;color:var(--ink2)">한계: 학생 역할은 사람이 아니라 대본과 AI였어요. 처음 결과를 보고 잘못 쓴 대본 2개를 고쳐 그것만 다시 돌렸고, 고치기 전에는 139/150이었어요.</p>
<h3>자동 테스트</h3><p>2026-12-23 기준. 앱 테스트 1,194개 통과 (212개는 화면 그리기용이라 건너뜀), 서버 테스트 1,467개 통과.</p>
<h3>실기기 측정 &amp; 사용자 반응</h3>
<p style="font-size:15px;color:var(--ink2);margin-top:6px"><b style="font-weight:600">Galaxy S24 (SM-S9210) · Android 17 · Profile</b> — Cold Start 435 ms, 평균 120 FPS, Jank 0건, Dart Heap 18.2 MB (<code>docs/w13-profiling-report.md</code>).</p>
<p class="li dot" style="font-size:15px;margin-top:8px">· <b>사용자 A</b>: “'처음 배운 적이 없다, 작은 것부터 말하라'고 되물어서 객관식보다 모르는 부분이 잘 드러났다.” → 질문 수 표시(1순위)·설정 순서(3순위) 보류</p>
<p class="li dot" style="font-size:15px">· <b>사용자 B</b>: “빠진 점과 내 원문을 나란히 보여 줘 좋다.” → AI 오판 주의 안내 반영(<code>7774d97</code>), 즉시 재판정(2순위)·수식 입력 보류</p>
<p class="li dot" style="font-size:15px">· <b>사용자 C</b>: “교훈 카드가 다시 돌아와 '지킴/다시 발생'을 보여 준다.” → 1/3/7/14/30일 복습 알림(4순위) 보류</p></div>
</div></section>
<section class="card" style="margin-top:24px"><h2>자주 나올 질문</h2><p><b style="font-weight:600">“{e(c.OBJ_Q)}”</b></p><p>{e(c.OBJ_A)}</p></section>
<section class="card" style="margin-top:24px"><h2>데이터 보호 요약</h2><dl class="safety">{safety}</dl><p class="fine">자세한 내용은 개인정보 페이지(privacy.html)에 있어요.</p></section>
<footer><b>수업용 가상 페이지 (실제 스토어 등록 아님).</b> 별점, 리뷰, 내려받기 수는 없어서 적지 않았어요. 연령은 제안이고, 앱 안에 나이를 확인하는 화면은 없어요.</footer>
</div></body></html>"""
open(os.path.join(out, "store.html"), "w").write(page)

# the three headline screenshots, framed for 1080 x 1920
for i, s in enumerate(c.SHOTS[:3], 1):
    f, role, cap, alt = s
    dark = i == 3
    bg, fg, fg3 = ("#1A1A19", "#FBFBF8", "#B9B9B2") if dark else ("#E6E6E1", "#151514", "#696963")
    first, _, rest = {1: ("막히는 곳을", "", "시험 전에 찾아요"), 2: ("AI가 되묻고,", "", "내 말로 답해요"), 3: ("배우고, 설명하고,", "", "통과하면 금색")}[i]
    open(os.path.join(out, "tools", f"frame-{i}.html"), "w").write(f"""<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><style>{FONTS.replace('url(fonts/','url(../fonts/')}
body{{width:1080px;height:1920px;background:{bg};color:{fg};position:relative;overflow:hidden;text-align:center}}
h1{{font-size:92px;line-height:1.28;letter-spacing:-1.5px;padding-top:88px;color:{fg}}}
.phone{{position:absolute;left:50%;top:388px;transform:translateX(-50%);width:640px;border:12px solid {'#3a3a37' if dark else '#1A1A19'};border-radius:64px;overflow:hidden;box-shadow:0 30px 90px rgba(21,21,20,.18)}}
.phone img{{display:block;width:100%}}
p{{position:absolute;bottom:34px;left:0;right:0;font-size:26px;color:{fg3}}}
</style></head><body><h1 class="serif">{e(first)}<br>{e(rest)}</h1><div class="phone"><img src="../img/{f}.png" alt="{e(alt)}"></div><p>데모 데이터 화면 · 수업용 가상 페이지 (실제 스토어 등록 아님)</p></body></html>""")
