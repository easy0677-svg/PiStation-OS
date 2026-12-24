#!/usr/bin/env python3
"""PiStation Linux bridge. Only local UI may invoke fixed application IDs."""
import http.server, json, os, secrets, subprocess, shutil
from pathlib import Path
from urllib.parse import urlsplit
BASE=Path(__file__).resolve().parent
UI=BASE/"ui"
HOST="127.0.0.1:8765"
TOKEN=secrets.token_urlsafe(32)
data=Path.home()/".config/pistation"
data.mkdir(parents=True,exist_ok=True)
settings=json.loads((BASE/"defaults.json").read_text())
settings.update(setupDone=True,welcomeScreen=True,coldBoot=False,autoUpdateCheck=False,controllerPassthrough=False,scanSteam=False,scanEpic=False,scanXbox=False,scanUbisoft=False,rescanOnStartup=False,steamAchievements=False,emulatorAchievements=False,profileName="Player",language="en",starPromptSeen=True)
try: settings.update(json.loads((data/"upstream-settings.json").read_text()))
except (OSError,ValueError): pass
commands={
 "steam": ["chromium","--user-data-dir="+str(data/"browser"),"--app=https://store.steampowered.com/"],
 "epic": ["chromium","--user-data-dir="+str(data/"browser"),"--app=https://store.epicgames.com/"],
 "steamlink": ["steamlink"],
 "browser": ["chromium","--user-data-dir="+str(data/"browser")],
 "youtube": ["chromium","--user-data-dir="+str(data/"browser"),"--app=https://www.youtube.com/"],
 "cloud": ["chromium","--user-data-dir="+str(data/"browser"),"--app=https://play.geforcenow.com/"],
 "files": ["pcmanfm"], "wifi":["nm-connection-editor"],"bluetooth":["blueman-manager"],
 "sound":["pavucontrol"],"terminal":["lxterminal"]
}
names={"steam":"Steam Store","epic":"Epic Games Store","steamlink":"Steam Link","browser":"Internet Browser","youtube":"YouTube","cloud":"Cloud Gaming","files":"Files","wifi":"Network","bluetooth":"Bluetooth","sound":"Sound","terminal":"Terminal"}
colors={"steam":"#285a91","epic":"#474951","steamlink":"#315f87","browser":"#2285c8","youtube":"#dc2947","cloud":"#387d51","files":"#d19a42","wifi":"#287bbb","bluetooth":"#6645be","sound":"#b74a92","terminal":"#435e76"}
symbols={"steam":"◉","epic":"E","steamlink":"⇄","browser":"◎","youtube":"▶","cloud":"☁","files":"▤","wifi":"◉","bluetooth":"ᛒ","sound":"♫","terminal":"⌘"}
if not shutil.which("steamlink"):
 names.pop("steamlink",None)
games=[dict(id=k,name=v,source="manual",category="media" if k in ("youtube","sound") else "game",installed=True,art={"tile":"tile.svg","hero":"hero.svg"},meta={"description":{"steam":"Sign in to the official Steam website; PC games need remote or cloud play.","epic":"Sign in to the official Epic website; PC games need a compatible cloud service.","steamlink":"Stream games from a separate PC running Steam.","cloud":"Link Steam or Epic accounts in GeForce NOW; Raspberry Pi browser support is not guaranteed."}.get(k,"PiStation • "+v)},launch={"type":"local","target":k}) for k,v in names.items()]
def call(cmd):
 if not shutil.which(cmd[0]): raise ValueError("Application unavailable")
 subprocess.Popen(cmd,start_new_session=True)
class Handler(http.server.SimpleHTTPRequestHandler):
 def __init__(self,*a,**kw):super().__init__(*a,directory=str(UI),**kw)
 def end_headers(self):
  self.send_header("X-Content-Type-Options","nosniff")
  super().end_headers()
 def reply(self,obj,status=200):
  b=json.dumps(obj).encode()
  self.send_response(status);self.send_header("Content-Type","application/json");self.send_header("Cache-Control","no-store");self.send_header("Content-Length",str(len(b)));self.end_headers();self.wfile.write(b)
 def do_GET(self):
  if self.headers.get("Host")!=HOST:self.send_error(403);return
  path=urlsplit(self.path).path
  if path=="/js/linux-bridge.js":
   b=("window.PI_TOKEN="+json.dumps(TOKEN)+";\n"+(UI/"js/linux-bridge.js").read_text()).encode()
   self.send_response(200);self.send_header("Content-Type","text/javascript");self.send_header("Cache-Control","no-store");self.end_headers();self.wfile.write(b);return
  if path.startswith("/art/"):
   parts=path.split("/")
   if len(parts)!=4 or parts[2] not in names or parts[3] not in ("tile.svg","hero.svg"):self.send_error(404);return
   k=parts[2];hero=parts[3]=="hero.svg";w,h=(1920,1080) if hero else (400,400)
   b=(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs><radialGradient id="g"><stop stop-color="{colors[k]}"/><stop offset="1" stop-color="#0b1020"/></radialGradient></defs><rect width="100%" height="100%" fill="url(#g)"/><text x="50%" y="54%" fill="white" font-size="{h//3}" text-anchor="middle" dominant-baseline="middle">{symbols[k]}</text></svg>').encode()
   self.send_response(200);self.send_header("Content-Type","image/svg+xml");self.end_headers();self.wfile.write(b);return
  # Only serve renderer; no directory listings or symlinks outside it.
  target=Path(self.translate_path(self.path)).resolve()
  if not target.is_relative_to(UI.resolve()):self.send_error(403);return
  if target.is_dir() and not (target/"index.html").is_file():self.send_error(404);return
  super().do_GET()
 def do_POST(self):
  if self.path!="/api" or self.headers.get("Host")!=HOST or self.headers.get("Origin")!="http://"+HOST or self.headers.get("X-PiStation-Token")!=TOKEN:self.send_error(403);return
  try:
   n=int(self.headers.get("Content-Length","0"))
   if not 0<n<=65536:raise ValueError("Bad request size")
   req=json.loads(self.rfile.read(n));m=req["method"];a=req.get("args",[])
   if m=="getState":result={"settings":settings,"games":games,"info":{"version":"PiStation preview","platform":"linux","steam":False},"running":[],"window":{"fullscreen":True,"focused":True}}
   elif m=="getInfo":result={"version":"PiStation preview","platform":"linux","steam":False}
   elif m=="setSettings":
    if not isinstance(a[0],dict):raise ValueError("Invalid settings")
    settings.update(a[0]);(data/"upstream-settings.json").write_text(json.dumps(settings));result=settings
   elif m=="launch":call(commands[a[0]]);result={"ok":True}
   elif m=="power":
    action={"shutdown":"poweroff","restart":"reboot","sleep":"suspend"}.get(a[0])
    if not action:raise ValueError("Unknown power action")
    call(["systemctl",action]);result=True
   elif m=="updateGame":
    g=next(g for g in games if g["id"]==a[0])
    for key in ("favorite","pinnedHome","hidden","category","name"):
     if key in a[1]:g[key]=a[1][key]
    result=g
   else:raise ValueError("Unsupported Linux command")
   self.reply({"result":result})
  except (ValueError,KeyError,IndexError,TypeError,StopIteration,OSError) as e:self.reply({"error":str(e)},400)
http.server.ThreadingHTTPServer(("127.0.0.1",8765),Handler).serve_forever()
