#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
feedback_container="juthoor-feedback-check-$$"
docker run --rm --name "$feedback_container" --network none --memory 256m --cpus 1 \
    -e POSTGRES_HOST_AUTH_METHOD=trust -d postgres:17@sha256:2d2b8998d31037bf721cfdf764d76ba74171b4fab3431b7f72c27c56ddbdf9e3 >/dev/null
trap 'docker stop "$feedback_container" >/dev/null' EXIT
feedback_ready=false
for attempt in {1..40}; do
    if docker exec "$feedback_container" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; then feedback_ready=true; break; fi
    sleep 0.25
done
if [ "$feedback_ready" != true ]; then echo 'Test PostgreSQL did not become ready' >&2; exit 1; fi
docker exec -i "$feedback_container" psql -U postgres -v ON_ERROR_STOP=1 < tests/feedback-bootstrap.sql >/dev/null
docker exec -i "$feedback_container" psql -U postgres -v ON_ERROR_STOP=1 < backend/schema.sql >/dev/null
docker exec -i "$feedback_container" psql -U postgres -v ON_ERROR_STOP=1 < tests/feedback-policies.sql
python3 scripts/check-feedback-concurrency.py "$feedback_container"
