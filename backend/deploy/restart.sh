#!/usr/bin/env bash
set -euo pipefail

# Script deploy/restart backend di server:
#   ./backend/deploy/restart.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"

echo "==> Pull perubahan terbaru..."
git -C "$ROOT_DIR" pull

echo "==> Install dependencies production (jika ada update)..."
npm --prefix "$BACKEND_DIR" install --omit=dev

echo "==> Restart service masjid-api..."
sudo systemctl restart masjid-api
sudo systemctl status masjid-api --no-pager

if command -v curl >/dev/null 2>&1; then
  echo ""
  echo "==> Health check:"
  curl -fsS http://127.0.0.1:3000/api/health
  echo ""
fi
