# PostgreSQL for product data, with `compose.yaml` for local development

Status: approved. Date: 2026-12-07.

## Intent

Store the product data (accounts, game types, Games, Participants, JoinRequests, and later Tickets and votes) in PostgreSQL in development, test and production. Technical data stays in SQLite. Provide a `compose.yaml` that runs the local PostgreSQL server.

## Goals

- `docker compose up -d` then `bin/rails db:prepare` gives a working development and test setup.
- Development, test, CI and production run the same PostgreSQL major version: **18**.
- Production is deployed with Kamal, PostgreSQL running as a Kamal accessory.

## Non-goals

- Moving the Solid Cache, Queue, Cable and Errors databases to PostgreSQL.
- Running the Rails application in Compose by default. It runs directly on the host; an optional `web` service (profile `app`, added after the first release of this spec) runs the development server in a container.
- Using Compose in production.
- Performing a real deployment: `config/deploy.yml` still holds placeholder servers.
- Migrating existing SQLite data (builder's assumption: there is no production data, since nothing is deployable yet).
- Database backups. They are required before real users rely on production.

## Approaches considered

| Approach | Trade-off | Decision |
|---|---|---|
| Compose for the local database, Kamal for production | Two tools, each doing its own job; reuses the existing Kamal setup | **Chosen** |
| Everything in PostgreSQL, Solid databases included | One engine, but more databases to operate for data that is disposable or local | Rejected |
| Only the accounts table in PostgreSQL | Games reference accounts: foreign keys and joins cannot span two engines | Rejected |
| Compose for the whole application, production included | One tool, but zero-downtime deploys, TLS and rollback must be rebuilt; the Kamal setup becomes dead | Rejected |
| PostgreSQL installed on the host, no Compose | Nothing to add, but versions drift between machines and no `compose.yaml` | Rejected |

## Design

### `compose.yaml`

One service, `db`:

- image `postgres:18`;
- published on `127.0.0.1:5433` only. Port 5432 is already used by a PostgreSQL installed on the development machine;
- fixed local-only user and password (`postgres` / `postgres`), acceptable because the port is not reachable from outside;
- named volume mounted on `/var/lib/postgresql` (the path used by the PostgreSQL 18 image, not `/var/lib/postgresql/data`);
- healthcheck with `pg_isready`.

### Gems

Add `pg` to the `Gemfile`. Keep `sqlite3`.

### `config/database.yml`

- `DB_HOST`, `DB_PORT`, `DB_USER` and `DB_PASSWORD` configure the PostgreSQL connections, defaulting to the Compose values, so local use needs no environment setup. Production has no default password.
- Databases:

| Environment | Database | Engine | Migrations path |
|---|---|---|---|
| development | `planning_poker_development` | PostgreSQL | `db/migrate` |
| test | `planning_poker_test` | PostgreSQL | `db/migrate` |
| production `primary` | `planning_poker_production` | PostgreSQL | `db/migrate` |
| production `cache` | `storage/production_cache.sqlite3` | SQLite | `db/cache_migrate` |
| production `queue` | `storage/production_queue.sqlite3` | SQLite | `db/queue_migrate` |
| production `cable` | `storage/production_cable.sqlite3` | SQLite | `db/cable_migrate` |
| production `errors` | `storage/production_errors.sqlite3` | SQLite | `db/errors_migrate` |

The `errors` entry fixes an existing defect: `config/environments/production.rb` connects Solid Errors to an `errors` database that `database.yml` does not declare.

### Schema

Regenerate `db/schema.rb` from the migrations on PostgreSQL. Check that the partial unique index `index_participants_on_user_id_active` is preserved. The `db/*_schema.rb` files of the Solid gems keep loading on SQLite and stay unchanged.

### Dockerfile

- Base stage: add `postgresql-client` (needed by the `dbc` Kamal alias). Keep the `sqlite3` package.
- Build stage: add `libpq-dev`.

### Kamal (`config/deploy.yml`, `.kamal/secrets`)

- Add a `db` accessory: `postgres:18`, a persistent directory mounted on `/var/lib/postgresql`, **no published port**.
- Set `DB_HOST: planning_poker-db` for the application.
- Pass the password as a secret, read from the environment by `.kamal/secrets`. Never commit its value.
- Keep the `storage` volume: it holds the SQLite databases and Active Storage files.
- `bin/docker-entrypoint` already runs `db:prepare`, which creates the production databases.

### CI (`.github/workflows/ci.yml`)

Add a `postgres:18` service with a healthcheck to the `test` job and pass the `DB_*` variables.

### Documentation

`README.md` gets the local setup steps.

## Changes outside the repository

`README.md` records the ones a developer or operator must perform.

| Where | Change | When |
|---|---|---|
| Development machine, Docker | `docker compose up` creates the `postgres:18` image, a container and a named volume | local setup |
| Development machine, PostgreSQL service | **No change.** The host service keeps port 5432 (other local projects appear to rely on it); Compose uses 5433 | decided 2026-12-07 |
| Deployment machine | provide the database password in the environment read by `.kamal/secrets` | before first deployment |
| Production server | Kamal creates the database container and its data directory; backups must be set up | first deployment |

## Acceptance

- RSpec and Cucumber pass locally against the Compose database, and in CI.
- `bin/rails db:seed` works on an empty database.
- `docker build .` succeeds.
- With `RAILS_ENV=production` against the Compose database, `db:prepare` creates the PostgreSQL database and the four SQLite files, and loads their schemas.
- SQLite is used only by the production `cache`, `queue`, `cable` and `errors` databases.
