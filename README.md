# Planning Poker

A platform that hosts team games, starting with Planning Poker. Vocabulary and rules are in [GLOSSARY.md](GLOSSARY.md).

## Local setup

Requirements: Ruby 3.4.13 (`.ruby-version`) and Docker with Compose.

```bash
docker compose up -d --wait
bundle install
bin/rails db:prepare
bin/dev
```

To run the server in a container instead of `bin/dev` (only Docker is needed):

```bash
docker compose --profile app up
```

Stop it with `Ctrl+C`, then `docker compose --profile app down`. The first start installs the gems in `tmp/bundle` and takes longer.

PostgreSQL 18 runs in Compose on `127.0.0.1:5433` (user and password `postgres`), so that it does not clash with a PostgreSQL installed on port 5432. Override with `DB_HOST`, `DB_PORT`, `DB_USER` and `DB_PASSWORD`.

`docker compose down` keeps the data; `docker compose down -v` erases it.

Data from the former SQLite development database is not copied.

## Tests

```bash
bundle exec rspec
bundle exec bin/cucumber
```

## Production

Production is deployed with [Kamal](https://kamal-deploy.org). PostgreSQL runs as the `db` accessory; the cache, queue, cable and errors databases are SQLite files in the `storage` volume.

Before a first deployment:

1. Replace the placeholder servers in `config/deploy.yml`.
2. Export `POSTGRES_PASSWORD` on the deploying machine.
3. Run `bin/kamal setup`.

**Database backups are not set up.** Set them up before real users rely on production.
