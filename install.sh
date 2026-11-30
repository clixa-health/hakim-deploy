#!/usr/bin/env bash
# Installs Hakim in /opt/hakim, or updates the scripts there.
#
#   curl -fsSL https://raw.githubusercontent.com/clixa-health/hakim-deploy/main/install.sh | sudo bash
#
# What it changes on this server, and nothing else:
#   /opt/hakim            this folder: compose.yml, .env, scripts, backups
#   /etc/cron.d/hakim     update check every 5 minutes, backup at 02:30
#   Docker                one project ("hakim"), its own network and volumes
#
# It never installs Docker or edits a firewall or anyone's web server. If
# ports 80 and 443 are free, Hakim serves HTTPS on them itself; if not, it
# listens on loopback only and prints what to add to the existing web server.
# Running it again keeps .env and the data and refreshes everything else.

set -euo pipefail

REPO="${HAKIM_DEPLOY_REPO:-clixa-health/hakim-deploy}"
BRANCH="${HAKIM_DEPLOY_BRANCH:-main}"
DIR=/opt/hakim

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n%s\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "Run it with sudo."
command -v docker >/dev/null || die "Docker is not installed. Install Docker Engine first (https://docs.docker.com/engine/install/), then run this again."
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is missing (the 'docker compose' command). Install the docker-compose-plugin package, then run this again."
command -v openssl >/dev/null || die "openssl is needed to generate the secrets."

say "Fetching the Hakim files into $DIR"
mkdir -p "$DIR"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://codeload.github.com/$REPO/tar.gz/$BRANCH" | tar xz -C "$tmp" --strip-components=1
for f in compose.yml compose.proxy.yml Caddyfile hakim .env.example README.md; do cp "$tmp/$f" "$DIR/$f"; done
rm -rf "$DIR/initdb" && cp -r "$tmp/initdb" "$DIR/initdb"
chmod +x "$DIR/hakim"

cd "$DIR"
if [ ! -f .env ]; then
  say "Creating .env with fresh secrets"
  cp .env.example .env
  for key in DB_PASSWORD AUTH_SECRET JWT_SECRET REGISTRY_SECRET DEV_AUTH_SECRET DEV_JWT_SECRET DEV_REGISTRY_SECRET; do
    sed -i "s|^$key=$|$key=$(openssl rand -hex 32)|" .env
  done
  # The way in: Hakim's own HTTPS if 80/443 are free, else behind the
  # server's web server.
  if ss -tlnH 2>/dev/null | awk '{print $4}' | grep -qE ':(80|443)$'; then
    sed -i 's/^HAKIM_EDGE=.*/HAKIM_EDGE=proxy/; s/^COMPOSE_PROFILES=.*/COMPOSE_PROFILES=dev/' .env
  fi
fi
chmod 600 .env

# Ask for the values only Hakim can give, when someone is at the keyboard.
# Under curl | bash the script is stdin, so the answers come from the terminal.
ask() {
  local key="$1" prompt="$2" value
  grep -q "^$key=." .env && return 0
  # /dev/tty can exist and still not open (ssh without -t, for one).
  { : < /dev/tty; } 2>/dev/null || return 0
  printf '%s: ' "$prompt" > /dev/tty
  IFS= read -r value < /dev/tty || true
  [ -n "$value" ] && sed -i "s|^$key=.*|$key=$value|" .env
  return 0
}
say "The values Hakim sent you (press Enter to skip one and fill it in .env later)"
ask GHCR_USER "GitHub user for the images"
ask GHCR_TOKEN "GitHub token for the images"

cat > /etc/cron.d/hakim <<'CRON'
# Hakim: take new releases within 5 minutes, back up every night.
*/5 * * * * root /opt/hakim/hakim update
30 2 * * * root /opt/hakim/hakim backup
CRON
chmod 644 /etc/cron.d/hakim

missing=$(grep -E '^GHCR_TOKEN=$' .env | cut -d= -f1 || true)
if [ -n "$missing" ]; then
  say "Almost done. Fill in $missing in $DIR/.env, then run: sudo $DIR/hakim up"
  exit 0
fi

say "Starting Hakim"
./hakim up

env_get() { sed -n "s/^$1=//p" .env | tail -1; }
if [ "$(env_get HAKIM_EDGE)" = proxy ]; then
  say "Ports 80/443 are in use here, so Hakim listens on loopback only."
  cat <<PROXY
Forward these hostnames from your web server (with HTTPS) to:
  $(env_get WEB_HOST)      ->  http://127.0.0.1:18080
  $(env_get API_HOST)      ->  http://127.0.0.1:18000
  $(env_get DEV_WEB_HOST)  ->  http://127.0.0.1:18081
  $(env_get DEV_API_HOST)  ->  http://127.0.0.1:18001
For nginx, one block per hostname, for example:
  client_max_body_size 25m;   # audio uploads; nginx's default of 1 MB stops anything over ~30 s
  location / { proxy_pass http://127.0.0.1:18080; proxy_set_header Host \$host;
               proxy_set_header X-Forwarded-Proto \$scheme; proxy_buffering off; }
PROXY
else
  say "Hakim serves HTTPS itself on ports 80/443. Certificates arrive once DNS points here."
fi
say "Done. Check it any time with: sudo $DIR/hakim status"
