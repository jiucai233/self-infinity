import os, sys, html
here = os.path.dirname(os.path.abspath(__file__)); out = os.path.dirname(here)
sys.path.insert(0, here)
import build_store as bs
e = html.escape
DATA = [  # what, when, AI, delete in the app
 ("이메일, 로그인 정보", "가입하고 로그인할 때. 비밀번호는 앱에서 Supabase로 바로 가고 우리 서버는 받지 않아요.", "보내지 않음", "기능 없음"),
 ("배우는 주제, 코스, 노드", "코스를 만들 때", "보냄", "가능 (코스·노드 삭제)"),
 ("심사에서 쓴 답, AI의 질문과 판정", "심사할 때", "보냄", "가능 (코스를 ‘기록도 함께’ 삭제하거나 노드를 삭제)"),
 ("반성과 교훈 카드", "떨어진 뒤 직접 적을 때", "보냄", "가능 (코스를 ‘기록도 함께’ 삭제하거나 노드를 삭제)"),
 ("홈 대화", "가이드와 대화할 때", "보냄 (최근 대화도 함께)", "기능 없음"),
 ("올린 파일의 글자", "PDF·TXT·MD를 올릴 때. 파일은 남기지 않고 글자만 최대 10만 자 저장해요.", "보냄 (코스를 만들거나 보완할 때)", "기능 없음"),
 ("생활 기록: 수면, 운동, 식사 메모, 집중, 스트레스, 몸무게, 말한 원문", "직접 말하거나 적을 때만", "보냄 (말한 원문, 대화할 때 오늘 기록)", "숫자는 고치거나 비우기 가능, 원문은 기능 없음"),
 ("이어지는 상황: 부상, 근무 시간, 시험 기간 등", "직접 적거나, AI가 말 속에서 골라 적을 때", "보냄", "가능"),
 ("노트", "노드에서 직접 적을 때", "보내지 않음", "가능"),
 ("목표, 되고 싶은 모습, 규칙", "나 화면에서 적을 때", "보냄", "가능 (목표는 삭제, 나머지는 비우기)"),
 ("일지(반성 질문의 답)", "오늘의 질문에 답할 때. 대화에도 함께 남아요.", "대화의 일부로 보낼 수 있음", "기능 없음"),
 ("사용량: AI 호출 수·토큰·시간, 음성 사용 시간", "AI를 쓸 때 자동으로", "보내지 않음", "기능 없음"),
]
WHERE = [
 ("Supabase", "로그인, 데이터 저장. 계정마다 저장 공간을 따로 나눠요."),
 ("Vercel", "앱 서버. 자료 검색어는 서버 기록(로그)에 남아요."),
 ("OpenAI", "질문, 판정, 코스 만들기, 대화 등. 웹의 목소리 기능, 분류, 제목 비교는 항상 OpenAI로 가요."),
 ("Anthropic (Claude)", "서버에 키가 있고 설정에서 Claude를 고른 계정만. 또는 판정 투표의 두 번째 모델로 설정했을 때."),
 ("DeepSeek, Moonshot (Kimi), Google (Gemini)", "코드에 연결은 있어요. 서버 설정이 이들을 고르면 갈 수 있어요. 배포 문서에는 지금 OpenAI를 쓴다고 적혀 있어요."),
 ("Tavily", "주제와 빠진 점으로 만든 검색어"),
 ("Google", "Google 로그인을 고를 때"),
 ("휴대폰의 음성 인식 서비스", "휴대폰에서 말로 입력할 때의 소리. 어떤 회사인지는 기기 설정에 따라 달라요."),
]
PERM = [
 ("마이크 (RECORD_AUDIO)", "말로 답하기, 음성 모드. 글로만 쓰면 필요 없어요.", "맞음"),
 ("인터넷 (INTERNET)", "로그인, 저장, AI 질문", "맞음"),
 ("파일", "권한 없이 시스템 파일 선택 창만 써요. 고른 파일 하나만 읽어요.", "맞음"),
 ("블루투스 (BLUETOOTH_CONNECT)", "앱에 이 기능이 없는데, 음성 입력 부품이 처음 마이크를 켤 때 함께 요청해요. 앱 설정에는 적혀 있지 않아요.", "안 맞음"),
 ("위치·카메라·연락처·알림", "요청하지 않아요.", "맞음"),
]
TODO = [
 ("보관 기간", "코드에 자동으로 지우는 기능이 없어요. 기간은 정해지지 않음."),
 ("계정 삭제", "앱에도 서버에도 기능이 없어요. 방법은 정해지지 않음."),
 ("운영자 접근", "내용은 앱에서 따로 암호화하지 않고 저장해요. 누가 언제 볼 수 있는지 규칙은 정해지지 않음."),
 ("AI 회사의 보관·학습 사용", "각 회사 약관을 확인하고 적어야 해요. 정해지지 않음."),
 ("나이 확인", "만 14세 이상을 제안하지만 앱 안에 확인 화면이 없어요."),
 ("가입 때 안내와 동의", "개인정보 안내 링크나 동의 화면이 앱에 아직 없어요."),
 ("문의처", "[문의 연락처 입력]"),
]
FIX = [
 "휴대폰 빌드(w13-device)는 암호화되지 않은 HTTP를 모든 주소에 허용해요. 출시 전에 꺼야 해요.",
 "블루투스 권한을 요청하지만 앱에 쓰는 기능이 없어요. 끄는 옵션을 넣으면 돼요.",
 "‘코스 삭제’는 기본이 숨기기예요. 칸을 체크해야 기록까지 지워져요.",
 "생활 기록의 숫자를 비워도 그날 말한 원문은 남아요.",
 "백업 설정이 없어서, 로그인 정보가 휴대폰 자동 백업에 들어갈 수 있어요.",
 "심사 화면에 ‘AI가 틀릴 수 있어요’ 안내가 아직 없어요.",
 "생활 화면은 ‘조언을 만들 때 하루하루의 기록은 AI가 받지 않는다’고 해요. 조언은 맞지만, 대화와 체크인에서는 그날 기록을 AI로 보내요.",
 "노트 화면은 ‘나만 볼 수 있어요’라고 해요. AI에게는 보내지 않지만, 우리 데이터베이스에 저장돼요.",
]
def cell(v):
    cls = "no" if v.startswith("기능 없음") or v == "안 맞음" else ("ok" if v.startswith("가능") or v in ("보내지 않음", "맞음") else "")
    return f'<td class="{cls}">{e(v)}</td>'
page = f"""<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Self-Infinity 개인정보와 데이터 보호 (수업용 초안)</title><style>{bs.FONTS}
body{{font-size:17px}}.wrap{{width:1440px;margin:0 auto;padding:0 56px 56px}}
.notice{{background:var(--night);color:var(--nightText);text-align:center;padding:16px 24px;font-weight:600;font-size:20px;margin:0 -56px 40px}}.notice i{{font-style:normal;color:var(--ember)}}
h1{{font-size:46px;line-height:1.25}}.lead{{font-size:19px;color:var(--ink2);margin-top:8px}}
h2{{font-size:24px;font-weight:600;margin-bottom:14px}}
.card{{background:var(--surface);border:1px solid var(--line);border-radius:20px;padding:30px 34px;margin-top:24px}}
.five{{display:grid;grid-template-columns:repeat(4,1fr);gap:28px}}.five div{{border-top:2px solid var(--ember);padding-top:12px}}.five b{{display:block;font-weight:600;font-size:19px;margin-bottom:4px}}
table{{width:100%;border-collapse:collapse}}th{{text-align:left;font-weight:600;font-size:15px;color:var(--ink3);padding:0 14px 8px 0}}td{{padding:10px 14px 10px 0;border-top:1px solid var(--line);vertical-align:top}}td:first-child{{font-weight:600}}
td.no{{color:var(--danger)}}td.ok{{color:var(--amber)}}
.cols{{display:grid;grid-template-columns:1fr 1fr;gap:24px}}.cols .card{{margin-top:24px}}
dl.r>div{{display:grid;grid-template-columns:190px 1fr;gap:18px;padding:10px 0;border-top:1px solid var(--line)}}dl.r>div:first-child{{border-top:0;padding-top:0}}dt{{font-weight:600}}
ol{{padding-left:24px}}ol li+li{{margin-top:8px}}
.warn{{border:1.5px dashed var(--danger);background:#FBF1EE}}
p,dd,li{{text-wrap:pretty}}p+p{{margin-top:8px}}
footer{{margin-top:32px;border-top:1px solid var(--line2);padding-top:18px;font-size:14px;color:var(--ink3)}}
</style></head><body><div class="wrap"><div class="notice"><i>수업용 가상 페이지</i> (실제 스토어 등록 아님)</div>
<h1 class="serif">개인정보와 데이터 보호</h1><p class="lead">앱 코드(2026-12-03, 커밋 44413c5)를 읽고 확인한 사실만 적은 초안이에요. 모르는 것은 ‘정해지지 않음’이라고 적었어요.</p>
<div class="card"><h2>한눈에</h2><div class="five">
<div><b>무엇을</b>계정 이메일, 공부하며 쓴 글, 직접 말하거나 적은 생활 기록을 저장해요.</div>
<div><b>AI</b>심사 답과 대화는 AI 회사로 보내 질문과 판정을 만들어요. AI는 틀릴 수 있어요.</div>
<div><b>목소리</b>휴대폰에서는 소리가 우리 서버로 오지 않아요. 글자만 와요.</div>
<div><b>지우기</b>코스와 노트는 앱에서 지워요. 계정 삭제 기능과 보관 기간은 아직 없어요.</div></div></div>
<div class="card"><h2>1. 모으는 정보</h2><table><colgroup><col style="width:27%"><col style="width:33%"><col style="width:18%"><col></colgroup><tr><th>정보</th><th>언제</th><th>AI 회사로</th><th>앱에서 지우기</th></tr>
{''.join('<tr><td>'+e(a)+'</td><td>'+e(b)+'</td>'+cell(x)+cell(d)+'</tr>' for a,b,x,d in DATA)}</table>
<p style="margin-top:14px;color:var(--ink2)">위치, 연락처, 사진, 광고 식별자는 모으지 않아요. 광고·분석 도구는 코드에 없어요.</p></div>
<div class="cols"><div>
<div class="card"><h2>2. 어디로 가나요</h2><dl class="r">{''.join(f'<div><dt>{e(a)}</dt><dd>{e(b)}</dd></div>' for a,b in WHERE)}</dl></div>
<div class="card"><h2>3. 목소리</h2><p><b style="font-weight:600">휴대폰</b>: 휴대폰의 음성 인식이 소리를 글자로 바꾸고, 앱은 글자만 서버로 보내요. 기기 안에서만 처리하도록 정해 두지 않아서, 소리가 음성 인식 회사의 서버로 갈 수 있어요.</p><p><b style="font-weight:600">웹</b>: 소리를 우리 서버를 거쳐, 또는 바로 OpenAI로 보내요. 우리 서버는 소리를 저장하지 않아요.</p><p>마이크는 말로 답하기를 누를 때만 요청해요. 거절해도 글로 쓸 수 있어요.</p></div>
<div class="card"><h2>4. 휴대폰에 남는 것</h2><p>고른 언어, 로그인 상태(세션). 심사 답이나 대화는 앱이 휴대폰에 저장하지 않아요. 로그아웃하면 로그인 상태는 지워져요.</p></div>
</div><div>
<div class="card"><h2>5. 권한 점검</h2><table><colgroup><col style="width:34%"><col><col style="width:104px"></colgroup><tr><th>권한</th><th>쓰는 곳</th><th>기능과 일치</th></tr>{''.join('<tr><td>'+e(a)+'</td><td>'+e(b)+'</td>'+cell(v)+'</tr>' for a,b,v in PERM)}</table></div>
<div class="card"><h2>6. 전송할 때 암호화</h2><p>AI 회사, 검색, 로그인 주소는 모두 HTTPS예요. 휴대폰용 배포 빌드도 HTTPS 서버 주소를 쓰도록 안내돼 있어요.</p><p>다만 휴대폰 빌드 설정이 HTTP도 허용해요. 저장할 때의 암호화는 코드에서 확인할 수 없었어요.</p></div>
<div class="card warn"><h2>7. 아직 정해지지 않은 것</h2><dl class="r">{''.join(f'<div><dt>{e(a)}</dt><dd'+(' style="color:var(--danger);font-weight:600"' if b.startswith("[") else '')+f'>{e(b)}</dd></div>' for a,b in TODO)}</dl></div>
</div></div>
<div class="card"><h2>8. 점검에서 찾은 문제</h2><ol style="columns:2;column-gap:56px">{''.join(f'<li style="break-inside:avoid">{e(x)}</li>' for x in FIX)}</ol></div>
<footer>수업용 가상 페이지 (실제 스토어 등록 아님). 법률 문서가 아니라 코드 점검 결과예요. 줄마다의 코드 위치는 facts.md에 있어요.</footer></div></body></html>"""
open(os.path.join(out, "privacy.html"), "w").write(page)
