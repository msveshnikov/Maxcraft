#!/usr/bin/env bash
# Puts the relay on the server: service "maxcraft-relay" on 127.0.0.1:8096, wss://maxims.top/maxcraft-ws through nginx.
# The nginx config is backed up first and reloaded only if `nginx -t` passes. Run again to update relay.js.
set -euo pipefail
cd "$(dirname "$0")"
SERVER=${SERVER:-ubuntu@severance.lol}
[ -d node_modules/ws ] || npm install --omit=dev --no-audit --no-fund
ssh "$SERVER" 'mkdir -p ~/maxcraft-relay'
scp -q -r relay.js package.json node_modules "$SERVER":~/maxcraft-relay/
ssh "$SERVER" 'bash -s' <<'REMOTE'
set -euo pipefail
sudo tee /etc/systemd/system/maxcraft-relay.service >/dev/null <<'UNIT'
[Unit]
Description=MaxCraft multiplayer relay
After=network.target

[Service]
User=ubuntu
WorkingDirectory=/home/ubuntu/maxcraft-relay
Environment=PORT=8096
Environment=HOST=127.0.0.1
ExecStart=/usr/bin/node relay.js
Restart=always
RestartSec=2
MemoryMax=300M

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable maxcraft-relay >/dev/null 2>&1
sudo systemctl restart maxcraft-relay
sleep 1; systemctl is-active maxcraft-relay
CONF=/etc/nginx/sites-available/maxims.top
if ! grep -q 'maxcraft-ws' "$CONF"; then
  BAK=~/maxims.top.nginx.bak-maxcraft-ws; sudo cp "$CONF" "$BAK"
  sudo python3 - "$CONF" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read(); a = "    location /space-ws {\n"
assert s.count(a) == 1, "space-ws block not found"
s = s.replace(a, """    location /maxcraft-ws {
        proxy_pass http://127.0.0.1:8096;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Country-Code $geoip2_data_country_iso_code;
        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
    }

""" + a)
open(p, "w").write(s)
PY
  if sudo nginx -t; then sudo systemctl reload nginx; else sudo cp "$BAK" "$CONF"; echo "nginx test failed, the old config is back" >&2; exit 1; fi
fi
echo "relay: wss://maxims.top/maxcraft-ws"
REMOTE
