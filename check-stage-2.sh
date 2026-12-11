#!/usr/bin/env bash
# Self-check for stage 2 (Assessment 2), run in the top folder of your team repository:
#
#   bash check-stage-2.sh            # files and the running stack
#   bash check-stage-2.sh --no-run   # files only, does not touch Docker containers
#
# It checks what can be checked on your laptop. Green here does not mean
# "passed": the checklist on the Assessment 2 sheet still counts, and every
# person must be able to explain every line.
#
# With the stack part, the script starts your stack (docker compose up -d --build),
# adds one entry named "check-stage-2", runs docker compose down and up, and looks
# for the entry again. It never deletes a volume. The stack keeps running afterwards.

set -u

RUN=1
[ "${1:-}" = "--no-run" ] && RUN=0

fails=0
warns=0

ok()   { printf '  ok     %s\n' "$1"; }
fail() { printf '  FAILED %s\n' "$1"; [ -n "${2:-}" ] && printf '         -> %s\n' "$2"; fails=$((fails + 1)); }
warn() { printf '  note   %s\n' "$1"; [ -n "${2:-}" ] && printf '         -> %s\n' "$2"; warns=$((warns + 1)); }

# check "<what>" "<hint if it fails>" <command...>
check() {
  what="$1"; hint="$2"; shift 2
  if "$@" >/dev/null 2>&1; then ok "$what"; else fail "$what" "$hint"; fi
}

has_line()  { grep -Eq "$1" "$2" 2>/dev/null; }
not_line()  { ! grep -Eq "$1" "$2" 2>/dev/null; }

if [ ! -d .git ]; then
  echo "Run this in the top folder of your team repository (where .git and compose.yaml are)."
  exit 2
fi

echo "Stage 2 self-check in $(pwd)"
echo

# ---------------------------------------------------------------- files
echo "Files in the repository"

check "Dockerfile exists" "write it (homework until 10.12., seat 1)" test -f Dockerfile
check "Dockerfile: base image pinned, not :latest" \
      "use a version, e.g. FROM python:3.12-slim" \
      has_line '^FROM[[:space:]]+[^[:space:]]+:[^[:space:]]+' Dockerfile
if has_line '^FROM[[:space:]]+[^[:space:]]+:latest' Dockerfile; then
  fail "Dockerfile: no :latest" "pin a version instead of :latest"
fi

check ".dockerignore lists .git, .venv and .env" \
      "one per line: .git, .venv, .env" \
      sh -c 'grep -qx "\.git/\{0,1\}" .dockerignore && grep -qx "\.venv/\{0,1\}" .dockerignore && grep -qx "\.env" .dockerignore'

check "compose.yaml exists" "the file is called compose.yaml, in the top folder" test -f compose.yaml
check "compose.yaml: no top-level name:" \
      "remove name: (it fixes the project name, so a fresh clone would pick up the old volume)" \
      not_line '^name:' compose.yaml
check "compose.yaml: app is built here (build: .)" \
      "under app: build: ." \
      has_line '^[[:space:]]+build:[[:space:]]*\.?' compose.yaml
check "compose.yaml: image name <user>/team-NN:stage-2" \
      "under app, next to build: .  ->  image: <user>/team-NN:stage-2" \
      has_line '^[[:space:]]+image:[[:space:]]*[A-Za-z0-9._-]+/team-[0-9]+:stage-2[[:space:]]*$' compose.yaml
check "compose.yaml: named volume for the database" \
      "under db: volumes: - db-data:/var/lib/postgresql/data, and at the end: volumes: db-data:" \
      sh -c 'grep -Eq "^[[:space:]]+-[[:space:]]*\"?[A-Za-z0-9_-]+:/var/lib/postgresql/data" compose.yaml && grep -Eq "^volumes:" compose.yaml'
check "compose.yaml: depends_on" \
      "under app: depends_on: - db" \
      has_line '^[[:space:]]+depends_on:' compose.yaml
check "compose.yaml: no password written out" \
      "POSTGRES_PASSWORD: \${POSTGRES_PASSWORD...}, the value goes into .env" \
      sh -c '! grep -Eq "^[[:space:]]*-?[[:space:]]*\"?POSTGRES_PASSWORD[:=][[:space:]]*[^\$[:space:]]" compose.yaml && ! grep -Eq "postgres(ql)?://[^:/@]+:[^\$@]+@" compose.yaml'

check ".env is ignored by Git" "add the line .env to .gitignore" git check-ignore -q .env
if git ls-files --error-unmatch .env >/dev/null 2>&1; then
  fail ".env is not committed" "git rm --cached .env, commit, then change the password: it stays in the history"
else
  ok ".env is not committed"
fi
if [ -n "$(git log --all --oneline -- .env 2>/dev/null)" ]; then
  warn ".env was committed at some point" "change the password: the old one is still in the Git history"
fi
check ".env.example is committed" "write .env.example with the same names and placeholder values, and commit it" \
      git ls-files --error-unmatch .env.example

check "README.md: ## How to run it" "add the section, the Docker way first" has_line '^## How to run it' README.md
check "README.md: ## Use of AI" "add the section; \"none\" is a valid entry" has_line '^## Use of AI' README.md
for f in docs/container.md docs/operations.md docs/architecture.md; do
  check "$f exists" "write it (see the Assessment 2 sheet)" test -s "$f"
done

if git rev-parse -q --verify refs/tags/stage-2 >/dev/null; then
  ok "tag stage-2 exists here (check on github.com that it is pushed)"
else
  warn "no tag stage-2 yet" "set it at the deadline, on the final state of main"
fi

# ---------------------------------------------------------------- Compose
echo
echo "How Compose reads it"

if ! command -v docker >/dev/null 2>&1; then
  fail "docker is installed" "install Docker Desktop, or work on a teammate's laptop"
  RUN=0
elif ! docker info >/dev/null 2>&1; then
  fail "Docker is running" "start Docker Desktop"
  RUN=0
else
  if [ ! -f .env ]; then
    fail ".env exists on this laptop" "cp .env.example .env, then put a real value in it"
  fi
  if err=$(docker compose config --quiet 2>&1); then
    ok "docker compose config: no errors"
  else
    fail "docker compose config: no errors" "$(printf '%s' "$err" | head -n 1)"
    RUN=0
  fi
  if [ "$RUN" -eq 1 ]; then
    services=$(docker compose config --services 2>/dev/null)
    for s in app db; do
      if printf '%s\n' "$services" | grep -qx "$s"; then ok "service $s"; else fail "service $s" "the services are called app and db"; fi
    done
  fi
fi

# ---------------------------------------------------------------- stack
if [ "$RUN" -eq 1 ]; then
  echo
  echo "The running stack (takes a minute)"

  started=1
  if out=$(docker compose up -d --build 2>&1); then
    ok "docker compose up -d --build"
  else
    started=0
    fail "docker compose up -d --build" "$(printf '%s\n' "$out" | grep -i 'error' | tail -n 1)"
    if printf '%s' "$out" | grep -qi 'port is already allocated\|address already in use'; then
      printf '         -> the port is taken, often by an older copy of this stack: docker ps, then docker compose down in that folder\n'
    fi
  fi

  port=$(docker compose port app 8000 2>/dev/null | head -n 1 | sed 's/.*://')
  if [ "$started" -eq 0 ]; then
    :
  elif [ -z "$port" ]; then
    fail "app publishes container port 8000" "under app: ports: - \"8080:8000\""
  else
    base="http://localhost:$port"
    up=0
    i=0
    while [ $i -lt 30 ]; do
      if curl -fs -m 2 "$base/" >/dev/null 2>&1; then up=1; break; fi
      i=$((i + 1)); sleep 2
    done
    if [ "$up" -eq 1 ]; then
      ok "the page answers on $base"
    else
      fail "the page answers on $base" "docker compose ps -a, then docker compose logs app"
    fi

    if [ "$up" -eq 1 ]; then
      mark="check-stage-2"
      code=$(curl -s -o /dev/null -w '%{http_code}' -m 5 -d "thing=$mark" -d "person=check" "$base/add")
      if curl -fs -m 5 "$base/" | grep -q "$mark"; then
        ok "an entry can be added (\"$mark\", delete it in the app if you like)"
        docker compose down >/dev/null 2>&1
        docker compose up -d >/dev/null 2>&1
        back=0
        i=0
        while [ $i -lt 30 ]; do
          if curl -fs -m 2 "$base/" 2>/dev/null | grep -q "$mark"; then back=1; break; fi
          i=$((i + 1)); sleep 2
        done
        if [ "$back" -eq 1 ]; then
          ok "the entry survives docker compose down and up"
        else
          fail "the entry survives docker compose down and up" "named volume for the database, see above; docker volume ls"
        fi
      else
        warn "could not add an entry (POST /add answered $code)" \
             "the script sends the fields thing and person, as in the template; check persistence by hand: add, down, up, look"
      fi
    fi
  fi
fi

# ---------------------------------------------------------------- result
echo
if [ "$fails" -eq 0 ]; then
  echo "All checks green ($warns note(s)). Now: the checklist on the sheet, and each person once from a fresh clone."
  exit 0
else
  echo "$fails check(s) FAILED, $warns note(s). Fix them, then run the script again."
  exit 1
fi
