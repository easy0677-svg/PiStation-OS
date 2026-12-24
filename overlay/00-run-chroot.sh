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
import subprocess, shutil, time, os
from tkinter import messagebox, simpledialog
import json
from pathlib import Path
root=tk.Tk()
root.title("PiStation OS Lite")
root.attributes("-fullscreen",True)
root.configure(bg="#101c36")
try:
    import pygame
    pygame.init()
    pygame.joystick.init()
except Exception:
    pygame=None
apps=[
 ("WWW","İnternet","Chromium ile internette gezin",["chromium"]),
 ("YT","YouTube","Video ve medya",["chromium","--app=https://www.youtube.com/"]),
 ("GF","Bulut oyun","GeForce NOW — uyumluluk cihaza bağlı",["chromium","--app=https://play.geforcenow.com/"]),
 ("DOS","Dosyalar","USB ve yerel dosyalar",["pcmanfm"]),
 ("NET","Ağ","Wi-Fi bağlantı ayarları",["nm-connection-editor"]),
 ("BT","Bluetooth","Oyun kolu ve aksesuarlar",["blueman-manager"]),
 ("SES","Ses","Ses çıkışı ve düzeyi",["pavucontrol"]),
 ("TER","Terminal","Linux komut satırı",["lxterminal"]),
 ("↻","Yeniden başlat","Sistemi yeniden başlat",["loginctl","reboot"]),
 ("⏻","Kapat","Sistemi güvenle kapat",["loginctl","poweroff"])
]
index=0
clock=tk.StringVar()
profile=tk.StringVar(value='Kullanıcı')
store=Path.home()/'.config/pistation/profiles.json'
try:
    profiles=json.loads(store.read_text())
    if not isinstance(profiles,list) or not all(isinstance(p,str) for p in profiles): profiles=[]
except Exception: profiles=[]
def choose_profile():
    win=tk.Toplevel(root)
    win.attributes('-fullscreen',True)
    win.configure(bg='#101c36')
    win.grab_set()
    tk.Label(win,text='Tekrar hoş geldin',font=('DejaVu Sans',38,'bold'),fg='white',bg='#101c36').pack(pady=(100,20))
    tk.Label(win,text='Kim kullanıyor?',font=('DejaVu Sans',22),fg='#b7cdec',bg='#101c36').pack(pady=12)
    panel=tk.Frame(win,bg='#101c36'); panel.pack(pady=45)
    def use(p):
        profile.set(p); win.destroy(); root.focus_force()
    def add():
        p=simpledialog.askstring('Yeni kullanıcı','Kullanıcı adın:',parent=win)
        if p and p.strip():
            p=p.strip()[:40]
            if p not in profiles: profiles.append(p)
            store.parent.mkdir(parents=True,exist_ok=True)
            store.write_text(json.dumps(profiles,ensure_ascii=False))
            use(p)
    for p in profiles:
        tk.Button(panel,text='●\n'+p,font=('DejaVu Sans',22),width=12,height=3,command=lambda p=p:use(p)).pack(side='left',padx=10)
    tk.Button(panel,text='+\nKullanıcı ekle',font=('DejaVu Sans',22),width=14,height=3,command=add).pack(side='left',padx=10)
    tk.Button(win,text='Misafir olarak devam et',command=lambda:use('Misafir')).pack(pady=20)
header=tk.Frame(root,bg="#101c36")
header.pack(fill="x",padx=45,pady=(35,10))
tk.Label(header,text="PiStation   /   Oyunlar ve medya",font=("DejaVu Sans",23),fg="white",bg="#101c36").pack(side="left")
tk.Button(header,textvariable=profile,command=choose_profile,bg='#22375a',fg='white',font=('DejaVu Sans',16)).pack(side='right',padx=20)
tk.Label(header,textvariable=clock,font=("DejaVu Sans",19),fg="white",bg="#101c36").pack(side="right")
tiles=tk.Frame(root,bg="#101c36")
tiles.pack(fill="x",padx=45,pady=45)
buttons=[]
name=tk.StringVar()
desc=tk.StringVar()
def select(i):
    global index
    index=i%len(apps)
    for j,b in enumerate(buttons):
        b.configure(bg="#427adb" if j==index else "#22375a",highlightbackground="#a7d6ff" if j==index else "#22375a")
    name.set(apps[index][1])
    desc.set(apps[index][2])
def launch():
    cmd=apps[index][3]
    if cmd[0]=="loginctl" and not messagebox.askyesno("PiStation",apps[index][2]+"?"): return
    if not shutil.which(cmd[0]):
        messagebox.showerror("PiStation","Uygulama bulunamadı: "+cmd[0]); return
    try: subprocess.Popen(cmd,start_new_session=True)
    except OSError as e: messagebox.showerror("PiStation",str(e))
for i,(icon,title,_,cmd) in enumerate(apps):
    b=tk.Button(tiles,text=icon+"\n"+title,font=("DejaVu Sans",14),fg="white",bg="#22375a",activebackground="#427adb",activeforeground="white",relief="flat",highlightthickness=2,height=4,command=lambda i=i:(select(i),launch()))
    b.grid(row=i//5,column=i%5,sticky="nsew",padx=7,pady=7)
    tiles.columnconfigure(i%5,weight=1)
    buttons.append(b)
tk.Label(root,textvariable=name,font=("DejaVu Sans",36,"bold"),fg="white",bg="#101c36").pack(anchor="w",padx=60)
tk.Label(root,textvariable=desc,font=("DejaVu Sans",19),fg="#b7cdec",bg="#101c36").pack(anchor="w",padx=60,pady=12)
tk.Label(root,text="← → ↑ ↓  Seç    Enter  Aç    Alt+F4  Uygulamadan dön",font=("DejaVu Sans",14),fg="#b7cdec",bg="#101c36").pack(side="bottom",pady=30)
root.bind("<Left>",lambda e:select(index-1))
root.bind("<Right>",lambda e:select(index+1))
root.bind("<Up>",lambda e:select(index-5))
root.bind("<Down>",lambda e:select(index+5))
root.bind("<Return>",lambda e:launch())
root.protocol("WM_DELETE_WINDOW",lambda:None)
last=0
def tick():
    global last
    clock.set(time.strftime("%H:%M"))
    if pygame:
        try:
            for e in pygame.event.get():
                if e.type==pygame.JOYDEVICEADDED: pygame.joystick.Joystick(e.device_index).init()
                if root.focus_displayof() is None: continue
                if e.type==pygame.JOYHATMOTION:
                    x,y=e.value
                    if x or y: select(index+x-y*5)
                if e.type==pygame.JOYAXISMOTION and time.monotonic()-last>0.25:
                    if e.axis in (0,1) and abs(e.value)>0.65:
                        select(index+(1 if e.value>0 else -1)*(5 if e.axis==1 else 1)); last=time.monotonic()
                if e.type==pygame.JOYBUTTONDOWN and e.button==0: launch()
        except Exception: pass
    root.after(80,tick)
select(0)
tick()
root.after(200,choose_profile)
root.mainloop()
PY
systemctl enable lightdm
