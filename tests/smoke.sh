#!/bin/bash
# End-to-end checks on local test pages in background tabs. BROWSER=brave to test Brave. Groups run at the same time,
# each as its own b session (own tabs). One group: tests/smoke.sh fields
T=$(mktemp -d); echo hello > "$T/a.txt"; mkfile -n 5m "$T/v.mp4"
ok() { grep -q -- "$2" <<<"$1" && echo "PASS $3" || echo "FAIL $3: $1"; }
basics() {
b go 'data:text/html,<input id=n placeholder=Name><select id=s><option>Red</option><option>Blue</option></select><input type=file id=f hidden><button onclick="o.textContent+=`clicked `">Go</button><div id=z style="width:200px;height:80px">Drop</div><fieldset><legend>Authorized?</legend><input type=radio name=a id=r1><label for=r1></label><span>Yes</span><input type=radio name=a id=r2><label for=r2></label><span>No</span></fieldset><canvas id=c width=400 height=60></canvas><p id=o></p><script>f.onchange=()=>o.textContent+="file:"+f.files[0].name+" ";z.ondragover=e=>e.preventDefault();z.ondrop=e=>{e.preventDefault();o.textContent+="drop:"+e.dataTransfer.files[0].size+" "};c.getContext("2d").font="28px Arial";c.getContext("2d").fillText("Canvas 4250",10,40)</script>' >/dev/null
ok "$(b el)" "input:text Name" el
ok "$(b fill Name Nadir)" "filled" fill
ok "$(b select 1 blue)" "selected Blue" select
ok "$(b c Go)" "clicked" click
ok "$(b up - "$T/a.txt")" "attached a.txt" upload
ok "$(b drop Drop "$T/v.mp4")" "dropped v.mp4" drop
ok "$(b x 0 400)" "clicked file:a.txt drop:5242880" page-state
ok "$(b ocr 2>&1)" "minimized\|Canvas 4250" ocr-in-bg
ok "$(b do 'f Name Nadir Ali ; e')" 'Name = "Nadir Ali"' batch
ok "$(b choose Authorized Yes)" "chosen: Authorized? → Yes" choose
ok "$(b form)" 'radio "Authorized?": .* Yes \[x\]' form
ok "$(b js 'throw new Error("x")' 2>&1)" "ERR: x" js-errors
ok "$(b until text clicked 3)" "ok" until
}
dialogs() {
b go 'data:text/html,<div role=dialog aria-modal=true style="width:400px;height:300px"><h3>Questions</h3><div><p>Asset classes?</p><div><div><div><input type=radio name=q id=r_1 aria-label="Asset classes?" style="opacity:0;width:0;height:0"></div></div><p>Yes</p></div><div><div><div><input type=radio name=q id=r_2 aria-label="Asset classes?" style="opacity:0;width:0;height:0"></div></div><p>No</p></div></div><select id=cc><option>Pakistan (+92)</option><option>Poland (+48)</option></select><button>Submit application</button></div>' >/dev/null
ok "$(b choose "asset classes" No)" "chosen: Asset classes? → No" li-radio
ok "$(b form)" 'radio "Asset classes?": 0 Yes | 1 No \[x\]' li-radio-form
ok "$(b x)" "\[Pakistan (+92) ▾\]" select-collapsed
ok "$(b js '$dlg.querySelectorAll("input")')" "2 elements" js-dlg
ok "$(b c Submit 2>&1)" "REFUSED" final-fuzzy
b js 'document.querySelector("h3").textContent="Other";1' >/dev/null
ok "$(b c 'Submit application' 2>&1)" "dialog changed" final-stale
b go 'data:text/html,<dialog open style="width:300px;height:150px"><h2 style="position:absolute;width:1px;height:1px;overflow:hidden">0 notifications</h2>You reached today limit<button>Got it</button></dialog>' >/dev/null
ok "$(b el)" "Got it" dlg-srheading
b go 'data:text/html,<input id=t placeholder=Tags><p id=o></p><script>t.onkeydown=e=>{if(e.key=="Enter"){o.textContent+="["+t.value+"]";t.value=""}}</script>' >/dev/null
ok "$(b tags Tags 'ai, python,go' >/dev/null; b x 0 100)" "\[ai\]\[python\]\[go\]" tags
b go 'data:text/html,<p>You applied for one seat only per family.</p><form><input name=a placeholder=Name></form><button onclick="o.textContent=`sent`">Submit</button><p id=o></p>' >/dev/null
ok "$(b c Submit --final)" "clicked" status-intro-text
}
inputs() {
b go 'data:text/html,<div role=dialog id=d style="width:300px;height:200px"><h2>Apply</h2><input id=dt placeholder=Date onclick="cal.hidden=false" onfocus="cal.hidden=false"><div id=cal class=datepicker hidden>calendar</div></div><p id=o></p><script>document.addEventListener("keydown",e=>{if(e.key=="Escape")d.remove()});document.addEventListener("mousedown",e=>{if(!cal.contains(e.target)&&e.target!=dt)cal.hidden=true})</script>' >/dev/null
b c Date >/dev/null
ok "$(b key esc; b js 'document.getElementById("d")?(cal.hidden?"kept-closed":"kept-open"):"gone"')" "kept-closed" esc-popup-in-dialog
b go 'data:text/html,<div role=dialog style="width:400px;height:300px"><h3>Review your application</h3><div><input type=file id=f1 hidden><label for=f1>Upload cover letter</label><input type=file id=f2 hidden><label for=f2>Upload resume</label></div><div><input type=radio name=cv id=a><label for=a><span>Old_CV.pdf</span></label></div><div><input type=radio name=cv id=b2 checked><label for=b2><span>Python_CV.pdf</span></label></div><p id=o></p><script>f1.onchange=()=>o.textContent+="cover ";f2.onchange=()=>o.textContent+="resume "</script></div>' >/dev/null
ok "$(b li review)" "CV: Python_CV.pdf$" li-review-selected-cv
ok "$(b up 'Upload resume' "$T/a.txt" >/dev/null; b js 'o.textContent')" "^resume $" upload-label-for
}
popups() {
b go 'data:text/html,<title>main</title><button id=l>Login</button><script>l.onclick=()=>{const w=window.open("about:blank","p","width=400,height=400");w.document.write("<title>popup</title>")}</script>' >/dev/null
b c Login >/dev/null; sleep 1.5
ok "$(b tabs | tr "\n" " ")" "popup .*active: 2" popup-adopted
b js 'window.close();1' >/dev/null; sleep 1.5
ok "$(b tabs)" "active: 1" popup-closed-returns
b go 'data:text/html,<input id=q placeholder=Q><p id=o></p>' >/dev/null
b js 'q.focus();1' >/dev/null
ok "$(b type hello >/dev/null; b js 'q.value')" "^hello$" type-focused
b go 'data:text/html,<iframe style="width:400px;height:200px" srcdoc="<input role=combobox aria-label=Proto placeholder=Proto>"></iframe>' >/dev/null
ok "$(b pick Proto UDP 2>&1)" "^[^E]" pick-in-iframe-no-crash
b go 'data:text/html,<select id=s aria-label=Color onchange="alert(`picked `+s.value)"><option>A</option><option>B</option></select><p id=o></p>' >/dev/null
ok "$(b select Color B 2>&1)" "auto-accepted: alert: picked B" alert-auto-accept
b go 'data:text/html,<div role=dialog style="width:300px;height:200px;opacity:0;position:fixed"><h3>OTP</h3><input placeholder=Code></div><input placeholder=Email>' >/dev/null
ok "$(b el)" "Email" hidden-dialog-ignored
}
until_() { # conditions that can never work say why
b go 'data:text/html,<title>U</title><p id=o>x</p>' >/dev/null
ok "$(b until 'document.querySelector("' 9 2>&1)" "not valid JavaScript" until-syntax
ok "$(b until 'document.querySelector("#no").value' 1 2>&1)" 'fails with "Cannot read.*now at' until-runtime
ok "$(b until false 1 2>&1)" "waited 1s" until-false-pause
ok "$(b js 'fetch("data:,hi").then(r=>r.text())' 2>&1)" "^hi$" js-promise
ok "$(b js 'const r=await Promise.resolve({a:1}); return r' 2>&1)" '^{"a":1}$' js-await
ok "$(b js 'await Promise.reject(new Error("nope"))' 2>&1)" "ERR: nope" js-await-error
ok "$(b js 'window.k=(window.k||0)+1; return window.k' 2>&1)" "^1$" js-return-runs-once
ok "$(b js 'var z=4; z+1' 2>&1)" "^5$" js-statements
ok "$(b js 'let a = ;' 2>&1)" "ERR: syntax" js-syntax
ok "$(b js 'nope.x' 2>/dev/null; echo "rc=$?")" "^rc=1$" js-error-not-in-stdout
}
errors() {
b go 'data:text/html,<button onclick="o.textContent+=`A`">Publish post</button><button onclick="w.innerHTML=w.innerHTML">Redraw</button><div id=w><button onclick="o.textContent+=`B`">Save draft</button></div><p id=o></p>' >/dev/null
ok "$(b click Pubish 2>&1; echo "rc=$?")" "rc=1" exit-code
ok "$(b click 'Publish now' 2>&1)" 'similar: "Publish post"' similar-labels
ok "$(b click '' 2>&1; b click 2>&1)" "usage: b click" empty-arg
ok "$(b fb 2>&1)" "usage: b fb" empty-feedback
ok "$(b do 'click Nothing ; click Save draft' 2>&1; b js 'o.textContent')" "stopped at step 1" do-stops
ok "$(b js 'o.textContent==""')" "true" do-later-steps-skipped
b el >/dev/null; b click Redraw >/dev/null
ok "$(b click 2 2>&1; b js 'o.textContent')" "^B$" stale-number-refound
ok "$(b click 77 2>&1)" "only had 3 items" number-out-of-range
b go https://example.org >/dev/null
ok "$(b click 1 2>&1)" "no numbered list" number-after-navigation
b go 'data:text/html,<button id=a style="position:absolute;top:50px;left:50px;width:100px;height:40px">Under</button><div style="position:absolute;top:0;left:0;width:300px;height:200px;background:pink">Cookie wall</div>' >/dev/null
ok "$(b rclick Under 2>&1)" "WARNING.*Cookie wall" covered-click
b go 'data:text/html,<button onclick="document.body.append(document.createElement(`hr`))">Add</button>' >/dev/null
ok "$(b rclick Add 2>&1)" "page changed" rclick-outcome
}
fields() {
b go 'data:text/html,<input id=u placeholder=Street oninput="if(/[a-z]/.test(value))value=``"><input id=d type=number min=1 max=30 placeholder=Period><input id=p type=password placeholder=Pass><input id=slow placeholder=Nation onfocus="if(!this.k){this.k=1;setTimeout(()=>this.blur(),60)}">' >/dev/null
ok "$(b fill Street Sukkur; b js 'u.value')" "^Sukkur$" fill-survives-validator
ok "$(b fill Period 99)" "INVALID: " fill-shows-limits
ok "$(b type Pass hunter2; b fill Pass hunter3)" "typed 7 chars$" password-never-printed
b type Nation Pakistan >/dev/null; ok "$(b js 'slow.value')" "^Pakistan$" type-late-focus
b go 'data:text/html,<div role=dialog style="position:fixed;left:0;top:0;width:200px;height:500px"><nav><a href=x>Overview</a></nav></div><input id=i placeholder="Inspect any URL" style="margin-left:300px"><div role=row tabindex=0 onclick="r.textContent=`opened`">Hani chat</div><p id=r></p>' >/dev/null
b type 'Inspect any URL' abc >/dev/null; ok "$(b js 'i.value')" "^abc$" nav-drawer-not-a-dialog
ok "$(b el)" "Hani chat" chat-rows-listed
b go 'data:text/html,<form onsubmit="event.preventDefault();o.textContent=`sent`+n.value"><input id=n type=number max=9 value=50 placeholder=Days><button onclick="event.preventDefault()">Send</button></form><p id=o></p>' >/dev/null
ok "$(b submit Send 2>&1)" "NOT submitted, Days" submit-invalid
b fill Days 5 >/dev/null; ok "$(b submit Send 2>&1; b js 'o.textContent')" "^sent5$" submit-ignored-click
ok "$(b submit Sen 2>&1)" "REFUSED" submit-guard
b go 'data:text/html,<div><input type=file id=f1 accept="image/*" hidden><input type=file id=f2 hidden><button>Attach</button></div><p id=o></p><script>f1.onchange=()=>o.textContent=`one `+f1.files[0].name;f2.onchange=()=>o.textContent=`two `+f2.files[0].name</script>' >/dev/null
ok "$(b upload Attach "$T/a.txt"; b js 'o.textContent')" "^two a.txt$" upload-right-input
b go 'data:text/html,<input type=file id=f accept=".png" hidden>' >/dev/null
ok "$(b upload - "$T/a.txt")" "only accepts .png.*does not show" upload-honest
}
dropdowns() {
b go 'data:text/html,<button id=b aria-haspopup=listbox onclick="setTimeout(()=>l.hidden=false,300)">Origin</button><ul id=l role=listbox hidden><li role=option onclick="b.textContent=this.textContent;l.hidden=true">KL SENTRAL</li><li role=option onclick="b.textContent=this.textContent">BUTTERWORTH</li></ul>' >/dev/null
ok "$(b select Origin 'KL Sentral' 2>&1; b js 'b.textContent')" "^KL SENTRAL$" select-on-button-menu
b go 'data:text/html,<div><select id=s style="display:none"><option>A</option><option value=pa>Pano Akil</option></select><div tabindex=0 role=button>Campus</div></div>' >/dev/null
ok "$(b select Campus 'Pano Akil' 2>&1; b js 's.value')" "^pa$" select-hidden-native
b go 'data:text/html,<input id=q placeholder=From autocomplete=off><ul id=l></ul><script>q.onkeydown=()=>setTimeout(()=>{l.innerHTML=[`Abu Dhabi (AUH)`,`Colombo - Sri Lanka (CMB)`].filter(x=>x.toLowerCase().includes(q.value.toLowerCase())).map(x=>`<li class=ac_odd>`+x+`</li>`).join(``);[...l.children].forEach(x=>{x.onmouseover=()=>x.o=1;x.onclick=()=>{if(x.o){q.value=x.textContent;l.innerHTML=``}}})},200)</script>' >/dev/null
ok "$(b pick From Colombo 2>&1; b js 'q.value')" "^Colombo - Sri Lanka" pick-jquery-autocomplete
ok "$(b pick From Zzz 2>&1; echo "rc=$?")" "rc=1" pick-no-option
b go 'data:text/html,<title>P</title><h1>Ticket</h1>' >/dev/null
b pdf "$T/x.pdf" >/dev/null; ok "$(head -c 5 "$T/x.pdf")" "%PDF" pdf
}
live() { # after an action b reports what really changed, however it arrives
b go 'data:text/html,<style>.r{color:red}</style><button id=a onclick="this.className=`r`;setTimeout(()=>o.textContent=`Order saved`,600)">Late</button><button onclick="o.innerHTML=`<i role=progressbar>Loading</i>`;setTimeout(()=>o.textContent=`Real result`,2000)">Spin</button><button aria-expanded=false onclick="this.setAttribute(`aria-expanded`,`true`)">Menu</button><button onclick="1">Dead</button><button onclick="d.showModal()">Edit</button><button onclick="t.textContent=`Total 5`">Count</button><button onclick="row.remove()">Remove</button><p id=row>Old row</p><p id=t>Total 4</p><p id=o></p><p id=k>0</p><dialog id=d style="width:300px;height:150px"><h2>Edit profile</h2><input placeholder=First><button onclick="d.close()">Close it</button></dialog><script>setInterval(()=>k.textContent=`12:00:`+Date.now()%1000,200)</script>' >/dev/null
ok "$(b click Late)" "page changed.*" live-late; ok "$(b x)" "Order saved" live-late-waited
ok "$(b click Spin | tr '\n' ' ')" "new:.*Real result" live-past-spinner
ok "$(b click Menu | tr '\n' ' ')" "now expanded=true" live-state
ok "$(b click Count | tr '\n' ' ')" "new:.*Total 5" live-number
ok "$(b click Remove | tr '\n' ' ')" "gone: Old row" live-gone
ok "$(b click Edit | tr '\n' ' ')" "dialog opened: Edit profile" live-dialog
ok "$(b click 'Close it' | tr '\n' ' ')" "dialog closed" live-dialog-closed
}
live2() {
b go 'data:text/html,<p id=o></p><p>Shop</p>' >/dev/null
b js 'setTimeout(()=>o.textContent="Payment received",2000);1' >/dev/null
ok "$(b watch 6 'payment received')" "new: .*Payment received" live-watch
ok "$(b watch 1 nothinglikethis 2>&1; echo "rc=$?")" "rc=1" live-watch-timeout
b go 'data:text/html,<button>Dead</button>' >/dev/null
ok "$(b click Dead)" "no change yet.*b rclick" live-dead
}
live3() {
b go "http://127.0.0.1:$PORT/a" >/dev/null
ok "$(b click Next | tr '\n' ' ')" "navigated: Page B | http.*/b" live-slow-navigation
ok "$(b x)" "Late content" live-page-settled
b go "http://127.0.0.1:$PORT/a" >/dev/null
ok "$(b enter Q | tr '\n' ' ')" "navigated: Page B" live-enter
}
x() { b js 1 >/dev/null 2>&1; /usr/bin/python3 -B -c "import sys,os;sys.path.insert(0,os.path.dirname(os.path.realpath(sys.argv[1])));import b;print(b.ext(sys.argv[2],**dict(a.split('=',1) for a in sys.argv[3:])))" "$(command -v b)" "$@"; }
dead() { # a site that is down never reads as ok, and never jams the tab
b go https://example.com >/dev/null
ok "$(b go http://127.0.0.1:9/x 2>&1; echo "rc=$?")" "did not load" dead-site
x detach >/dev/null
ok "$(b go https://example.com; b url)" "https://example.com/ | Example" dead-recovers
ok "$(b go chrome://version 2>&1)" "browser's own pages" browser-page-refused
ok "$(b open https://example.org; b tabs | tr '\n' ' ')" "active: 2" open-second-tab
}
dead2() {
b go https://example.com >/dev/null
x nav url=chrome://version >/dev/null; sleep 1; x detach >/dev/null 2>&1
ok "$(b text 2>&1; echo "rc=$?")" "may not touch.*b go URL" locked-page-explained
ok "$(b go https://example.com; b url)" "https://example.com/ | Example" locked-page-recovers
}
dead3() {
b go "http://127.0.0.1:$PORT/a" >/dev/null
ok "$(B_TIMEOUT=3 b go "http://127.0.0.1:$PORT/hang" 2>&1)" "did not answer in 3s" hung-site
ok "$(b url)" "about:blank" hung-site-does-not-jam
b go "http://127.0.0.1:$PORT/a" >/dev/null
ok "$(b go "http://127.0.0.1:$PORT/drip"; b text)" "First text" slow-files-text-usable
b go "http://127.0.0.1:$PORT/a" >/dev/null
ok "$(b reload; b click Next | tr '\n' ' ')" "navigated: Page B" reload-then-click
ok "$(b back; b url)" "Page A" back
}
PORT=$((20000+RANDOM%20000))
/usr/bin/python3 - $PORT <<'PY' &
import http.server, sys, time
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        if s.path.startswith('/b'):
            time.sleep(2)  # a slow server: the click must not be reported as "no change"
        if s.path in ('/hang', '/slow.js'):
            time.sleep(25)
        body = '<title>Drip</title><p>First text</p><script src=/slow.js></script>'.encode() if s.path == '/drip' else ('<title>Page A</title><a href=/b>Next</a><form action=/b><input name=q placeholder=Q></form>' if s.path == '/a' else
                '<title>Page B</title><p id=o></p><script>setTimeout(()=>o.textContent="Late content",100)</script>').encode()
        s.send_response(200); s.send_header('Content-Type', 'text/html'); s.end_headers(); s.wfile.write(body)
    def log_message(s, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
PY
SRV=$!; trap 'kill $SRV 2>/dev/null' EXIT
# the tab the user is looking at: it must be the same before and after
front() { /usr/bin/python3 - "$HOME/.ghosttab/$([ "$BROWSER" = brave ] && echo brave || echo chrome).sock" <<'PY'
import json, socket, sys
s = socket.socket(socket.AF_UNIX); s.settimeout(5); s.connect(sys.argv[1]); s.sendall(b'{"op":"state","bg":false,"s":"front"}\n')
print(json.loads(json.loads(s.makefile().readline())['r'])['url'])
PY
}
FRONT=$(front)
G=${*:-basics dialogs inputs popups until_ errors fields dropdowns live live2 live3 dead dead2 dead3}
for g in $G; do
  ( export B_SESSION="smoke-$g-$$" B_NAME="smoke $g"; b bg on >/dev/null; $g; b bg close >/dev/null ) >"$T/$g.out" 2>&1 &
  PIDS="$PIDS $!"
done
wait $PIDS
{ for g in $G; do cat "$T/$g.out"; done; ok "$([ "$(front)" = "$FRONT" ] && echo same || echo "was $FRONT")" "^same$" your-tab-untouched; } | tee "$T/all"
echo "$(grep -c ^PASS "$T/all") passed, $(grep -c ^FAIL "$T/all") failed"
! grep -qv ^PASS "$T/all"; R=$?; rm -rf "$T"; exit $R
