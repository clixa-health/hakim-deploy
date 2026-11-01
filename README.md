# Hakim server

This repository runs Hakim Click on a server that also runs other services.
It is built to stay out of their way:

- One Docker Compose project, named `hakim`, in `/opt/hakim`.
- Its own network. No container joins any other network.
- **It never touches your web server or firewall.** If ports 80 and 443 are
  free, Hakim serves HTTPS on them itself (certificates are automatic). If
  your web server already uses them, Hakim listens on four loopback-only
  ports instead, and the installer prints what to add to your web server.
- Every container has a memory and CPU limit. The total is about 4 GB and
  4 CPUs. Real use is about 1.7 GB.
- Logs rotate at 30 MB per container.

## Before you start

You need Docker Engine with the Compose plugin (`docker compose version`
must work). The installer does not install Docker.

If Docker is not on this server yet, note one thing before you install it.
Docker adds its own iptables rules, and any port a container publishes is
reachable even when UFW blocks it. Hakim publishes only 80 and 443 (when
they are free) or loopback ports, but other containers you add later might.

Hakim needs about 2 GB of free memory and 6 GB of disk.

## DNS

Four names must point at this server's public IP (A records, in whoever
manages the domain's DNS; for clixahealthcare.com that is cPanel's Zone
Editor):

| Name | What it is |
|---|---|
| `hakimclick.clixahealthcare.com` | the website (switch it last: it points at the old site today) |
| `api.hakimclick.clixahealthcare.com` | its clinical service |
| `dev.hakimclick.clixahealthcare.com` | the demo copy |
| `api-dev.hakimclick.clixahealthcare.com` | the demo copy's clinical service |

## Install

```
curl -fsSL https://raw.githubusercontent.com/clixa-health/hakim-deploy/main/install.sh | sudo bash
```

The installer asks for two values (a GitHub user and token, so the server
can download Hakim's private images). Hakim sends them to you privately.
Paste each one when it asks. If you skip one, add it to `/opt/hakim/.env`
later, then run `sudo /opt/hakim/hakim up`.

On its first start Hakim fills its empty databases (the guideline index,
settings and demo accounts) by itself. That takes about a minute.

The demo accounts work only on the dev copy. On production they are
suspended, so production needs its first administrator:

1. That person signs up on the site with their own password.
2. You run `sudo /opt/hakim/hakim make-admin their@email.com`.
3. They sign in again and see the admin console.

From the console they add test accounts for testers and set their passwords.
Production starts with one test account, `tester@clixahealthcare.com`, which
has no password until an administrator makes one.

The installer changes only these things:

| What | Where |
|---|---|
| The Hakim files, settings and backups | `/opt/hakim` |
| Two scheduled jobs: update check every 5 minutes, backup at 02:30 | `/etc/cron.d/hakim` |
| One Docker project, its network and volumes | all named `hakim` |
| Ports 80 and 443, only if nothing else uses them | Caddy, for HTTPS |

You can run it again at any time. It keeps `.env` and the data, and it
refreshes the scripts.

## Day to day

Nothing. New releases install themselves within 5 minutes.

When you want to check:

```
sudo /opt/hakim/hakim status      # containers, health, memory
sudo /opt/hakim/hakim logs api    # follow one service's logs
cat /opt/hakim/update.log         # when each update happened
```

## If something goes wrong

| Problem | Do this |
|---|---|
| A release is broken | `sudo /opt/hakim/hakim rollback v0.3.1` (the last good release). Undo it with `rollback main`. |
| Hakim uses too much memory | `sudo /opt/hakim/hakim down` stops all of it. No data is lost. `up` starts it again. |
| You need the data back | `sudo /opt/hakim/hakim restore clinical /opt/hakim/backups/clinical-2026-10-19.dump` |

Backups are in `/opt/hakim/backups`. They are kept for 7 days. Copy them
somewhere off this server if you can.

## Remove Hakim completely

```
sudo /opt/hakim/hakim down
sudo docker volume rm hakim_db hakim_caddy   # deletes the data
sudo rm -rf /opt/hakim /etc/cron.d/hakim
```

## What runs

| Container | What it is |
|---|---|
| `web` | the Hakim Click website and admin console |
| `api` | the clinical service behind it |
| `web-dev`, `api-dev` | a test copy of both, used for demos, with its own data (turn it off with `COMPOSE_PROFILES=` in `.env`) |
| `db` | PostgreSQL 18 with pgvector: four databases |
| `embedder` | the small model that indexes questions for guideline search |
| `caddy` | HTTPS for the four names (only when ports 80/443 were free) |
| `seed` | runs once on the first start to fill the databases, then stops |
