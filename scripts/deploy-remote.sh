#!/bin/bash
# EC2 上で実行するデプロイ処理。scripts/deploy.ps1 から転送・実行される（直接実行はしない）。
# 使い方: bash deploy-remote.sh [--seed]
set -euo pipefail

UPLOAD_DIR=/tmp/coffee-bean-log-deploy
FRONTEND_DIR=/var/www/coffee-bean-log
BACKEND_DIR=/opt/coffee-bean-log/backend
ENV_FILE=/etc/coffee-bean-log/env
UV="$HOME/.local/bin/uv"
SEED="${1:-}"

echo "==> 画面（frontend/dist）を配置"
find "$FRONTEND_DIR" -mindepth 1 -delete
tar -xzf "$UPLOAD_DIR/frontend.tar.gz" -C "$FRONTEND_DIR"

echo "==> API（backend）を配置"
# .venv は残して、次回の uv sync を速くする
find "$BACKEND_DIR" -mindepth 1 -maxdepth 1 ! -name .venv -exec rm -rf {} +
tar -xzf "$UPLOAD_DIR/backend.tar.gz" -C "$BACKEND_DIR"

cd "$BACKEND_DIR"

echo "==> 依存パッケージをインストール（uv sync）"
"$UV" sync --frozen --no-dev

# DATABASE_URL を読み込む（user_data で作成済み）
set -a
# shellcheck source=/dev/null
. "$ENV_FILE"
set +a

echo "==> マイグレーション（alembic upgrade head）"
"$UV" run --frozen --no-dev alembic upgrade head

if [ "$SEED" = "--seed" ]; then
  echo "==> サンプルデータを投入"
  "$UV" run --frozen --no-dev python -m scripts.seed
fi

echo "==> API を再起動"
sudo systemctl restart coffee-bean-log-api

rm -rf "$UPLOAD_DIR"

echo "==> ヘルスチェック（nginx 経由で /api/health）"
for _ in $(seq 1 15); do
  if curl -fsS http://127.0.0.1/api/health; then
    echo
    echo "==> デプロイ完了"
    exit 0
  fi
  sleep 2
done

echo "ヘルスチェックに失敗しました。API のログ:" >&2
sudo journalctl -u coffee-bean-log-api -n 50 --no-pager >&2
exit 1
