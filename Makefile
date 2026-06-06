.PHONY: help setup up down restart logs create-db init-superset backup restore status \
        local-setup local-up local-down local-destroy local-create-db local-init local-logs local-status \
        backup-all restore-all \
        komodo-up komodo-down komodo-logs komodo-status

COMPOSE_DB      := docker compose -f database/docker-compose.yml
COMPOSE_TRAEFIK := docker compose -f traefik/docker-compose.yml
COMPOSE_SUPERSET:= docker compose -f superset/docker-compose-traefik-external.yml
COMPOSE_KOMODO  := docker compose -f komodo/docker-compose.yml

help:
	@echo "Usage: make <target>"
	@echo ""
	@echo "  setup           Copy .env.example files to .env for first-time config"
	@echo "  up              Start all stacks in order (database → traefik → superset → komodo)"
	@echo "  down            Stop all stacks"
	@echo "  restart         Restart all stacks"
	@echo "  logs            Tail logs from all stacks"
	@echo "  create-db       Create app databases/users that don't exist yet (safe to repeat)"
	@echo "  init-superset   Run DB migrations and create Superset admin user"
	@echo "  backup          Backup PostgreSQL to database/backups/"
	@echo "  restore FILE=   Restore PostgreSQL from a backup file"
	@echo "  backup-all      Full backup: database + volumes + config → backups/"
	@echo "  restore-all FILE= Restore everything from a backup-all archive"
	@echo "  status          Show container status for all stacks"
	@echo "  komodo-up       Start Komodo stack"
	@echo "  komodo-down     Stop Komodo stack"
	@echo "  komodo-logs     Tail Komodo logs"
	@echo "  komodo-status   Show Komodo container status"

setup:
	@for dir in database traefik superset komodo; do \
	  if [ ! -f $$dir/.env ]; then \
	    cp $$dir/.env.example $$dir/.env; \
	    echo "Created $$dir/.env — fill in passwords before continuing!"; \
	  else \
	    echo "$$dir/.env already exists, skipping."; \
	  fi \
	done
	@chmod 600 traefik/acme.json 2>/dev/null || touch traefik/acme.json && chmod 600 traefik/acme.json
	@echo ""
	@echo "Next steps:"
	@echo "  1. Edit database/.env, traefik/.env, superset/.env with real values"
	@echo "  2. Run: make up"
	@echo "  3. Run: make create-db"
	@echo "  4. Run: make init-superset"

up: up-database up-traefik up-superset up-komodo

up-database:
	$(COMPOSE_DB) --env-file database/.env up -d
	@echo "Waiting for database services to be healthy..."
	@docker wait $$(docker ps -q --filter "name=postgres-db") 2>/dev/null || true
	$(COMPOSE_DB) ps

up-traefik:
	$(COMPOSE_TRAEFIK) --env-file traefik/.env up -d
	$(COMPOSE_TRAEFIK) ps

up-superset:
	$(COMPOSE_SUPERSET) --env-file superset/.env up -d --build
	$(COMPOSE_SUPERSET) ps

up-komodo:
	$(COMPOSE_KOMODO) --env-file komodo/.env up -d
	$(COMPOSE_KOMODO) ps

create-db:
	@bash database/create-app-db.sh database/.env postgres-db superset/.env

down:
	-$(COMPOSE_KOMODO) down
	-$(COMPOSE_SUPERSET) down
	-$(COMPOSE_TRAEFIK) down
	-$(COMPOSE_DB) down

restart:
	$(MAKE) down
	$(MAKE) up

logs:
	docker compose \
	  -f database/docker-compose.yml \
	  -f traefik/docker-compose.yml \
	  -f superset/docker-compose-traefik-external.yml \
	  logs -f

# Runs DB migrations and initialises roles/permissions inside the running container.
init-superset:
	docker exec superset_app python3 -c \
	  "from superset import create_app; from flask_migrate import upgrade; app = create_app(); ctx = app.app_context(); ctx.__enter__(); upgrade(); ctx.__exit__(None,None,None)"
	docker exec superset_app superset init
	@echo ""
	@echo "Superset initialised. Create an admin user with:"
	@echo "  docker exec -it superset_app superset fab create-admin"

backup:
	cd database && bash backup.sh backup

restore:
	@if [ -z "$(FILE)" ]; then echo "Usage: make restore FILE=database/backups/<file>.sql.gz"; exit 1; fi
	cd database && bash backup.sh restore ../$(FILE)

backup-all:
	bash backup.sh

restore-all:
	@if [ -z "$(FILE)" ]; then echo "Usage: make restore-all FILE=backups/<file>.tar.gz"; exit 1; fi
	bash restore.sh $(FILE)

komodo-up:
	$(COMPOSE_KOMODO) --env-file komodo/.env up -d --build

komodo-down:
	$(COMPOSE_KOMODO) down

komodo-logs:
	$(COMPOSE_KOMODO) logs -f

komodo-status:
	$(COMPOSE_KOMODO) ps

status:
	@echo "=== database ==="
	$(COMPOSE_DB) ps
	@echo ""
	@echo "=== traefik ==="
	$(COMPOSE_TRAEFIK) ps
	@echo ""
	@echo "=== superset ==="
	$(COMPOSE_SUPERSET) ps
	@echo ""
	@echo "=== komodo ==="
	$(COMPOSE_KOMODO) ps

# ==============================================================================
# Local development (no domain, no TLS, HTTP on localhost:8088)
# On Windows use setup-local.ps1 instead.
# ==============================================================================
COMPOSE_LOCAL := docker compose -f local/docker-compose.yml --env-file local/.env --project-name eaohp-local

local-setup:
	@if [ ! -f local/.env ]; then \
	  cp local/.env.example local/.env; \
	  echo "Created local/.env — ready to use as-is for local testing"; \
	else \
	  echo "local/.env already exists, skipping."; \
	fi

local-create-db:
	@bash database/create-app-db.sh local/.env eaohp-local-postgres local/.env

local-up: local-setup
	$(COMPOSE_LOCAL) up -d --build

local-down:
	$(COMPOSE_LOCAL) down

local-destroy:
	$(COMPOSE_LOCAL) down -v

local-init:
	docker exec eaohp-local-superset python3 -c \
	  "from superset import create_app; from flask_migrate import upgrade; app = create_app(); ctx = app.app_context(); ctx.__enter__(); upgrade(); ctx.__exit__(None,None,None)"
	docker exec eaohp-local-superset superset init
	docker exec eaohp-local-superset superset fab create-admin \
	  --username admin --firstname Admin --lastname User \
	  --email admin@localhost --password admin 2>/dev/null || true
	@echo ""
	@echo "Ready: http://localhost:8088  (admin / admin)"

local-logs:
	$(COMPOSE_LOCAL) logs -f

local-status:
	$(COMPOSE_LOCAL) ps
