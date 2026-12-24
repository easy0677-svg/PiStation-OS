#!/bin/bash
set -eu
if ! id pistation >/dev/null 2>&1; then
  useradd -m -s /bin/bash pistation
fi
for group in video audio input render plugdev; do
  if getent group "$group" >/dev/null; then usermod -aG "$group" pistation; fi
done
install -d /opt/pistation /etc/lightdm/lightdm.conf.d /usr/share/xsessions
cat > /etc/lightdm/lightdm.conf.d/90-pistation.conf <<'EOF'
[Seat:*]
autologin-user=pistation
autologin-user-timeout=0
user-session=pistation
EOF
cat > /usr/share/xsessions/pistation.desktop <<'EOF'
[Desktop Entry]
Name=PiStation
Exec=/opt/pistation/session
Type=Application
EOF
cat > /opt/pistation/session <<'EOF'
#!/bin/sh
openbox &
/usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1 &
xset s off -dpms
exec python3 /opt/pistation/launcher.py
EOF
chmod 755 /opt/pistation/session
cat > /opt/pistation/launcher.py <<'PY'
import tkinter as tk
from tkinter import simpledialog,messagebox
import math,random,time,json,shutil,subprocess
from pathlib import Path
root=tk.Tk()
root.title("PiStation OS")
root.attributes("-fullscreen",True)
c=tk.Canvas(root,bg="#080c18",highlightthickness=0)
c.pack(fill="both",expand=True)
try:
 import pygame
 pygame.init()
 pygame.joystick.init()
 pads=[pygame.joystick.Joystick(i) for i in range(pygame.joystick.get_count())]
 for p in pads:p.init()
except Exception: pygame=None
store=Path.home()/".config/pistation/profiles.json"
try:
 profiles=json.loads(store.read_text())
 profiles=[p for p in profiles if isinstance(p,str)][:12]
except Exception:profiles=[]
apps=[
 ("✦","Keşfet","Konsolun, tek bir ana ekranda.", "#526bda",None),
 ("◎","İnternet","Chromium ile web dünyasını keşfet.","#168bd1",["chromium"]),
 ("▶","YouTube","Videolar ve müzik.","#e43d5e",["chromium","--app=https://www.youtube.com/"]),
 ("☁","Bulut oyun","GeForce NOW • cihaz uyumluluğuna bağlı.","#479d65",["chromium","--app=https://play.geforcenow.com/"]),
 ("▤","Dosyalar","Yerel depolama ve USB.","#d19345",["pcmanfm"]),
 ("◉","Wi-Fi","Ağ bağlantılarını yönet.","#338dbb",["nm-connection-editor"]),
 ("ᛒ","Bluetooth","Aksesuarlarını bağla.","#7956d8",["blueman-manager"]),
 ("♫","Ses","Ses çıkışı ve düzeyi.","#c756a6",["pavucontrol"]),
 ("⌘","Terminal","Linux araçları.","#536a80",["lxterminal"])
]
mode="profile"; selected=0; tab=0; profile="Misafir"; quick=0; recent=[]; hit=[]; frame=0; last=0
rng=random.Random(17)
particles=[(rng.random(),rng.random(),rng.random(),rng.choice(["#4367ac","#4d9da9","#ba789e","#6687ae"])) for _ in range(85)]
def rgb(h):return tuple(int(h[i:i+2],16) for i in (1,3,5))
def mix(a,b,t):return "#%02x%02x%02x"%tuple(int(x+(y-x)*t) for x,y in zip(rgb(a),rgb(b)))
def txt(x,y,s,size=20,color="white",anchor="center",bold=False):
 c.create_text(x,y,text=s,fill=color,font=("DejaVu Sans",max(9,int(size*S)),"bold" if bold else "normal"),anchor=anchor)
def rect(x,y,w,h,fill,outline="",width=1):
 c.create_rectangle(x,y,x+w,y+h,fill=fill,outline=outline,width=width)
def button(x,y,w,h,fn):
 hit.append((x,y,x+w,y+h,fn))
def circle(x,y,r,fill,outline="",width=1):
 c.create_oval(x-r,y-r,x+r,y+r,fill=fill,outline=outline,width=width)
def choose(p):
 global profile,mode,selected
 profile=p;mode="home";selected=0
def add():
 p=simpledialog.askstring("Yeni kullanıcı","Profil adı:",parent=root)
 if p and p.strip():
  p=p.strip()[:30]
  if p not in profiles:
   if len(profiles)>=12:return
   profiles.append(p)
   store.parent.mkdir(parents=True,exist_ok=True)
   store.write_text(json.dumps(profiles,ensure_ascii=False))
  choose(p)
def setmode(m):
 global mode,selected,quick
 mode=m;selected=0;quick=0
def items():
 if mode=="profile":return ["+"]+profiles+["Misafir"]
 return [apps[i] for i in ([0,1,3,4,5,6,7,8] if tab==0 else [0,2,1,7])]
def run(cmd):
 if not shutil.which(cmd[0]):messagebox.showerror("PiStation","Uygulama bulunamadı: "+cmd[0]);return
 try:subprocess.Popen(cmd,start_new_session=True)
 except OSError as e:messagebox.showerror("PiStation",str(e))
def power(cmd):
 if messagebox.askyesno("PiStation","Onaylıyor musun?"):run(["systemctl",cmd])
def activate():
 global mode
 if mode=="profile":
  p=items()[selected]
  if p=="+":add()
  else:choose(p)
 elif mode=="quick":
  actions=[lambda:run(["pavucontrol"]),lambda:run(["nm-connection-editor"]),lambda:run(["blueman-manager"]),lambda:setmode("profile"),lambda:power("reboot"),lambda:power("poweroff")]
  actions[quick]()
 else:
  a=items()[selected]
  if a[4]:
   recent[:]=[a[1]]+[x for x in recent if x!=a[1]][:4]
   run(a[4])
def move(d):
 global selected,quick
 if mode=="quick":quick=(quick+d)%6
 else:selected=(selected+d)%len(items())
def switch(t):
 global tab,selected
 tab=t;selected=0
def pick(i):
 global selected
 selected=i
def pickquick(i):
 global quick
 quick=i;activate()
def click(e):
 for x,y,x2,y2,fn in reversed(hit):
  if x<=e.x<=x2 and y<=e.y<=y2:fn();break
def draw():
 global S,frame
 W=max(640,c.winfo_width());H=max(360,c.winfo_height());S=min(W/1280,H/720)
 hit.clear();c.delete("all");frame+=1
 accent=items()[selected][3] if mode=="home" else "#4269bc"
 for j in range(48):
  y=H*j/48;t=j/48
  rect(0,y,W,H/48+1,mix("#080b15",accent,.09+.24*math.sin(t*math.pi)))
 for j in range(15,0,-1):
  x=W*.78;y=H*.53;r=H*j*.047
  circle(x,y,r,mix("#10172a",accent,(16-j)*.035))
 for x,y,z,col in particles:
  xx=(x*W+frame*(.10+z*.18))%W;yy=H*(.66+.32*y)+math.sin(frame*.025+x*14)*H*.017
  rr=(1+z*2.6)*S;circle(xx,yy,rr,col)
 txt(W*.94,H*.055,time.strftime("%H:%M"),19,"#d8e2f4")
 if mode=="profile":
  txt(W/2,H*.22,"Tekrar hoş geldin",38,bold=True)
  txt(W/2,H*.29,"Bu kontrolcüyü kim kullanıyor?",19,"#aab9ce")
  ps=items();visible=min(5,len(ps));start=max(0,min(selected-2,len(ps)-visible));step=min(W*.17,170*S)
  for j,p in enumerate(ps[start:start+visible]):
   i=start+j;x=W/2+(j-(visible-1)/2)*step;y=H*.52;r=(55 if i==selected else 44)*S
   if i==selected:
    for k in range(6,0,-1):circle(x,y,r+k*3*S,"",mix("#273950","#a4dbff",1-k/7),2)
   circle(x,y,r,"#28354b" if p=="+" else ["#3c6ed3","#9859cf","#168c98","#d27a67"][i%4],"#dcecff" if i==selected else "",2)
   txt(x,y,"+" if p=="+" else p[:1].upper(),43,bold=True)
   txt(x,y+r+25*S,"Kullanıcı ekle" if p=="+" else p,16)
   button(x-step/2,y-r-12*S,step,2*r+48*S,lambda i=i:(pick(i),activate()))
  txt(W/2,H*.88,"←  →   Seç     ✕ / Enter   Onayla",16,"#aab9ce")
 else:
  txt(W*.055,H*.065,"Oyunlar",24,"white" if tab==0 else "#8191aa","w",tab==0)
  txt(W*.17,H*.065,"Medya",24,"white" if tab else "#8191aa","w",tab==1)
  button(W*.04,0,W*.12,H*.12,lambda:switch(0));button(W*.16,0,W*.12,H*.12,lambda:switch(1))
  txt(W*.72,H*.055,"⚙",23);button(W*.69,0,W*.06,H*.12,lambda:setmode("quick"))
  circle(W*.79,H*.055,19*S,"#526bda");txt(W*.79,H*.055,profile[:1].upper(),15)
  button(W*.765,0,W*.05,H*.12,lambda:setmode("profile"))
  aa=items();x=W*.055;y=H*.135;side=min(W*.09,H*.15)
  for i,a in enumerate(aa):
   sz=side*(1.18 if i==selected else .88);yy=y+(side*1.18-sz)/2
   if i==selected:
    rect(x-5*S,yy-5*S,sz+10*S,sz+10*S,"#405a83","#d7efff",2)
   for k in range(16):rect(x,yy+sz*k/16,sz,sz/16+1,mix(a[3],"#10162a",k/23))
   txt(x+sz/2,yy+sz*.48,a[0],38 if i==selected else 28,bold=True)
   if i==selected:txt(x,yy+sz+18*S,a[1],16,"#d5e1f5","w")
   button(x,yy,sz,sz,lambda i=i:(pick(i),activate()))
   x+=sz+12*S
  a=aa[selected];txt(W*.06,H*.43,a[1],49,anchor="w",bold=True)
  txt(W*.06,H*.51,a[2],20,"#cbd8ed","w")
  if selected==0:
   txt(W*.06,H*.60,"Hoş geldin, "+profile,24,anchor="w")
   cards=[("Son kullanılan",recent[0] if recent else "Henüz uygulama açılmadı","#263a62"),("Medya","YouTube ve internet","#492d58"),("Sistem","Ağ • Ses • Aksesuarlar","#214d58")]
   for i,(title,sub,col) in enumerate(cards):
    xx=W*.06+i*W*.29;rect(xx,H*.67,W*.27,H*.16,col,"#5a7190");txt(xx+14*S,H*.71,title,19,anchor="w",bold=True);txt(xx+14*S,H*.77,sub,15,"#cbd8ed","w")
  else:
   rect(W*.06,H*.60,175*S,46*S,"#e8effb");txt(W*.06+87*S,H*.60+23*S,"Aç",20,"#10182a",bold=True);button(W*.06,H*.60,175*S,46*S,activate)
  txt(W*.06,H*.94,"L1/R1 • Sekmeler     Enter • Aç     F1 • Hızlı menü",15,"#b5c5db","w")
  if mode=="quick":
   rect(W*.045,H*.56,W*.91,H*.39,"#111c30","#526b92",2)
   txt(W*.07,H*.61,"Kontrol merkezi",25,anchor="w",bold=True)
   for i,(sym,title) in enumerate([("♫","Ses"),("◉","Wi-Fi"),("ᛒ","Bluetooth"),("●","Profil"),("↻","Yeniden başlat"),("⏻","Kapat")]):
    x=W*.12+i*W*.15;y=H*.76
    circle(x,y,34*S,"#4a75be" if i==quick else "#2b3d59","#cdeaff" if i==quick else "",2)
    txt(x,y,sym,28);txt(x,y+54*S,title,15);button(x-50*S,y-40*S,100*S,105*S,lambda i=i:pickquick(i))
def key(e):
 if e.keysym in ("Left","Right"):move(-1 if e.keysym=="Left" else 1)
 elif e.keysym=="Return":activate()
 elif e.keysym in ("F1","Home") and mode!="profile":setmode("home" if mode=="quick" else "quick")
 elif e.keysym=="Escape" and mode=="quick":setmode("home")
 elif e.keysym.lower() in ("q","e") and mode=="home":switch(0 if e.keysym.lower()=="q" else 1)
def tick():
 global last
 if pygame:
  try:
   for e in pygame.event.get():
    if e.type==pygame.JOYDEVICEADDED:
     p=pygame.joystick.Joystick(e.device_index);p.init();pads.append(p)
    if root.focus_displayof() is None:continue
    if e.type==pygame.JOYHATMOTION and e.value[0]:move(e.value[0])
    if e.type==pygame.JOYAXISMOTION and e.axis==0 and abs(e.value)>.65 and time.monotonic()-last>.24:move(1 if e.value>0 else -1);last=time.monotonic()
    if e.type==pygame.JOYBUTTONDOWN:
     if e.button==0:activate()
     elif e.button in (4,5) and mode=="home":switch(0 if e.button==4 else 1)
     elif e.button in (8,10) and mode!="profile":setmode("home" if mode=="quick" else "quick")
     elif e.button==1 and mode=="quick":setmode("home")
  except Exception:pass
 draw();root.after(100,tick)
root.bind("<Key>",key)
c.bind("<Button-1>",click)
root.protocol("WM_DELETE_WINDOW",lambda:None)
root.after(150,tick)
root.mainloop()
PY
systemctl enable lightdm
systemctl set-default graphical.target
