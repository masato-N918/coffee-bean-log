#!/bin/bash
# EC2 の初回起動時に1回だけ実行されるセットアップ。
# 実行ログは EC2 上の /var/log/cloud-init-output.log で確認できる。
# Terraform の templatefile で読み込むため、ドル記号＋波かっこの形は Terraform の変数として展開される
# （シェルの変数は波かっこなしの $NAME で書く）。
set -euxo pipefail

APP_USER=ec2-user
FRONTEND_DIR=/var/www/coffee-bean-log
BACKEND_DIR=/opt/coffee-bean-log/backend
ENV_DIR=/etc/coffee-bean-log

# --- タイムゾーン -----------------------------------------------------------
# Python の datetime.now()（サンプルデータの投入など）やログの時刻を日本時間にする。
# ローカルの MySQL・RDS のパラメータグループ（time_zone = Asia/Tokyo）とそろえる
timedatectl set-timezone Asia/Tokyo

# --- パッケージ -------------------------------------------------------------
dnf install -y nginx

# uv（Python 本体と依存パッケージは、デプロイ時の uv sync で uv が用意する）。
# 作り直しても同じ環境になるよう、ローカルと同じバージョンを指定する（要件定義書の 6.1 バージョン）
UV_VERSION=0.13.9
sudo -u "$APP_USER" -i sh -c "curl -LsSf https://astral.sh/uv/$UV_VERSION/install.sh | sh"

# --- 配置先ディレクトリ -----------------------------------------------------
# 画面（frontend/dist）と API（backend）は SCP で ec2-user として転送するため、所有者を ec2-user にする
install -d -o "$APP_USER" -g "$APP_USER" -m 755 "$FRONTEND_DIR"
install -d -o "$APP_USER" -g "$APP_USER" -m 755 "$BACKEND_DIR"
# 環境変数ファイル（DATABASE_URL）の置き場所。パスワードを含むため root と ec2-user 以外は読めないようにする
# （ec2-user はデプロイ時に alembic upgrade head の前に読み込む）
install -d -o root -g "$APP_USER" -m 750 "$ENV_DIR"

# --- nginx ------------------------------------------------------------------
# 標準の nginx.conf には 80 番の既定 server ブロックがあるため、最小構成に置き換える
cat > /etc/nginx/nginx.conf <<'EOF'
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log notice;
pid /run/nginx.pid;

include /usr/share/nginx/modules/*.conf;

events {
    worker_connections 1024;
}

http {
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';
    access_log /var/log/nginx/access.log main;

    sendfile on;
    tcp_nopush on;
    keepalive_timeout 65;
    server_tokens off;

    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    include /etc/nginx/conf.d/*.conf;
}
EOF

cat > /etc/nginx/conf.d/coffee-bean-log.conf <<EOF
server {
    listen 80 default_server;
    server_name _;

    root $FRONTEND_DIR;
    index index.html;

    # 画面（Vue Router の history モード）：存在しないパスは index.html を返す
    location / {
        try_files \$uri \$uri/ /index.html;
    }

    # API：FastAPI 側のルートが /api から始まるため、パスはそのまま転送する
    location /api {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
EOF

nginx -t
systemctl enable --now nginx

# --- API（FastAPI）の systemd ユニット ---------------------------------------
# 配置だけ行い、起動はデプロイ時（uv sync・alembic upgrade head の後）に行う
cat > /etc/systemd/system/coffee-bean-log-api.service <<EOF
[Unit]
Description=coffee-bean-log API (FastAPI)
After=network-online.target
Wants=network-online.target

[Service]
User=$APP_USER
Group=$APP_USER
WorkingDirectory=$BACKEND_DIR
EnvironmentFile=$ENV_DIR/env
ExecStart=/home/$APP_USER/.local/bin/uv run --frozen --no-dev uvicorn app.main:app --host 127.0.0.1 --port 8000
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload

# --- DB の接続情報 ------------------------------------------------------------
# Parameter Store から DATABASE_URL を取得して環境変数ファイルに書く。
# パスワードがログに残らないよう、この部分はコマンドの表示（set -x）を止める
set +x
DATABASE_URL=$(aws ssm get-parameter \
  --region "${region}" \
  --name "${database_url_parameter}" \
  --with-decryption \
  --query Parameter.Value \
  --output text)
install -o root -g "$APP_USER" -m 640 /dev/null "$ENV_DIR/env"
printf 'DATABASE_URL=%s\n' "$DATABASE_URL" > "$ENV_DIR/env"
unset DATABASE_URL
set -x
