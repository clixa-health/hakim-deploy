#!/usr/bin/env bash
# Build hakim-seed from the databases as they are now, and push it.
#
#   NEON_URL=postgresql://...  ./build.sh
#
# Needs a GitHub login that can write packages
# (gh auth refresh -h github.com -s write:packages).
set -euo pipefail
cd "$(dirname "$0")"
ORG="${HAKIM_ORG:-clixa-health}"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cp Dockerfile seed.sh "$work/"

docker exec clinical-rag-db pg_dump -U clinical -Fc clinical_rag > "$work/clinical.dump"
timeout 300 docker run --rm pgvector/pgvector:pg18 pg_dump -Fc --no-owner "${NEON_URL:?set NEON_URL to the web database}&connect_timeout=10" > "$work/web.dump"
ls -la "$work"/*.dump

gh auth token | docker login ghcr.io -u "$(gh api user --jq .login)" --password-stdin >/dev/null
docker build -t "ghcr.io/$ORG/hakim-seed:latest" "$work"
docker push -q "ghcr.io/$ORG/hakim-seed:latest"
