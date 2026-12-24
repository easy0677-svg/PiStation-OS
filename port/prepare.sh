#!/bin/bash
set -euo pipefail
git clone --depth 1 https://github.com/arisqz/PS5-GameLauncher.git upstream-launcher
mkdir -p overlay/files
cp -a upstream-launcher/renderer overlay/files/ui
cp upstream-launcher/src-tauri/src/default_settings.json overlay/files/defaults.json
cp upstream-launcher/LICENSE overlay/files/UPSTREAM-LICENSE
git -C upstream-launcher rev-parse HEAD > overlay/files/UPSTREAM-REVISION
cp port/bridge.js overlay/files/ui/js/linux-bridge.js
sed -i 's@<script src="js/bridge.js"></script>@<script src="js/linux-bridge.js"></script>@' overlay/files/ui/index.html
cp port/server.py overlay/files/server.py
cat > overlay/01-run.sh <<'SH'
#!/bin/bash
set -eu
install -d "$ROOTFS_DIR/opt/pistation/upstream"
cp -a files/. "$ROOTFS_DIR/opt/pistation/upstream/"
cat > "$ROOTFS_DIR/opt/pistation/session" <<'SESSION'
#!/bin/sh
openbox &
/usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1 &
xset s off -dpms
python3 /opt/pistation/upstream/server.py &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 2
if kill -0 "$server" 2>/dev/null; then
  chromium --app=http://127.0.0.1:8765/ --start-fullscreen --no-first-run --user-data-dir="$HOME/.config/pistation-ui"
fi
kill "$server" 2>/dev/null || true
exec python3 /opt/pistation/launcher.py
SESSION
chmod 755 "$ROOTFS_DIR/opt/pistation/session"
SH
chmod +x overlay/01-run.sh
cat > overlay/02-run-chroot.sh <<'STEAMLINK'
#!/bin/bash
# Optional package; failure does not prevent creation of the base image.
set -e
if apt-cache show steamlink >/dev/null 2>&1; then
  apt-get install -y steamlink || echo "Steam Link unavailable; cloud and store shortcuts remain."
fi
STEAMLINK
chmod +x overlay/02-run-chroot.sh
