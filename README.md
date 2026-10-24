# Hakim server

This repository runs Hakim Click on a server that also runs other services.
It is built to stay out of their way:

- One Docker Compose project, named `hakim`, in `/opt/hakim`.
- Its own network. No container joins any other network.
- **No ports are opened.** Traffic comes in through a Cloudflare Tunnel,
  which connects outward. Your web server and firewall are not touched.
- Every container has a memory and CPU limit. The total is about 4 GB and
  4 CPUs. Real use is about 1.7 GB.
- Logs rotate at 30 MB per container.

## Before you start

You need Docker Engine with the Compose plugin (`docker compose version`
must work). The installer does not install Docker.

If Docker is not on this server yet, note one thing before you install it.
Docker adds its own iptables rules, and any port a container publishes is
reachable even when UFW blocks it. Hakim publishes no ports, but other
containers you add later might.

Hakim needs about 2 GB of free memory and 6 GB of disk.

## Install

```
curl -fsSL https://raw.githubusercontent.com/clixa-health/hakim-deploy/main/install.sh | sudo bash
```

The installer asks for three values. Hakim sends them to you privately.
Paste each one when it asks. If you skip one, add it to `/opt/hakim/.env`
later, then run `sudo /opt/hakim/hakim up`.

The installer changes only these things:

| What | Where |
|---|---|
| The Hakim files, settings and backups | `/opt/hakim` |
| Two scheduled jobs: update check every 5 minutes, backup at 02:30 | `/etc/cron.d/hakim` |
| One Docker project, one network, one volume | all named `hakim` |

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
sudo docker volume rm hakim_db       # deletes the data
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
| `tunnel` | the Cloudflare connection that brings traffic in |
