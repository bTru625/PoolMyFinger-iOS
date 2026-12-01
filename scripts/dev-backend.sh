#!/bin/bash
# Local dev helper (Brett, via Claude, 2026-12-01).
# Checks the backend (migrations, tests), starts the dev server on :8000, and saves
# smoke-test answers to scripts/logs/ so the API connection work can be checked.
# Run from Terminal:  "$HOME/Desktop/XCode Projects/PMF/scripts/dev-backend.sh"
# Stop the server with Ctrl-C.
# Options: SKIP_TESTS=1 skips the tests; HOST=0.0.0.0 lets a real iPhone on the same Wi-Fi
# reach it (then set API_BASE_URL to http://<this Mac's IP>:8000/v1 in Config/Secrets.xcconfig).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
BACKEND="$HERE/../../pool-my-finger-backend"
LOG="$HERE/logs"
mkdir -p "$LOG"
cd "$BACKEND" || exit 1

echo "== Migrations"
{ date; echo "-- current"; uv run alembic current; echo "-- heads"; uv run alembic heads; } 2>&1 | tee "$LOG/alembic.txt"

if [ "${SKIP_TESTS:-0}" != "1" ]; then
  echo "== Tests (a minute or two)"
  uv run pytest -q 2>&1 | tail -40 | tee "$LOG/pytest.txt"
fi

# Smoke test once the server is up (public routes only).
(
  for _ in $(seq 1 30); do curl -s -o /dev/null localhost:8000/health && break; sleep 1; done
  {
    date
    echo "-- /health";    curl -s localhost:8000/health; echo
    echo "-- /health/db"; curl -s localhost:8000/health/db; echo
    echo "-- /v1/me (no token)"; curl -s -i localhost:8000/v1/me | head -12; echo
  } > "$LOG/smoke.txt" 2>&1
  curl -s 'localhost:8000/v1/pools?days=7' > "$LOG/pools.json"
  FIRST=$(python3 -c "import json;d=json.load(open('$LOG/pools.json'));print(d[0]['id'])" 2>/dev/null)
  [ -n "$FIRST" ] && curl -s "localhost:8000/v1/pools/$FIRST" > "$LOG/pool_detail.json"
) &

echo "== Server (Ctrl-C to stop)"
uv run fastapi dev app/main.py --host "${HOST:-127.0.0.1}" 2>&1 | tee "$LOG/server.txt"
