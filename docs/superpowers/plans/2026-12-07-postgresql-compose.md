# PostgreSQL for Product Data Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Store product data in PostgreSQL 18 in every environment, with `compose.yaml` running the local server and Kamal running the production one.

**Architecture:** `primary` moves to PostgreSQL; the production `cache`, `queue`, `cable` and `errors` databases stay SQLite files in the `storage` volume. Rails runs on the host in development; only the database is containerised.

**Tech Stack:** Rails 8.1, Ruby 3.4.13, `pg` gem, `sqlite3` (kept), Docker Compose, Kamal, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-07-postgresql-compose-design.md`

## Global Constraints

- Image `postgres:18` everywhere (Compose, CI, Kamal). Data volume path: `/var/lib/postgresql`.
- Local PostgreSQL is published on `127.0.0.1:5433`. Do not stop or change the host PostgreSQL on 5432.
- Local user and password: `postgres` / `postgres`. No production password in the repository.
- Variables: `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`. Defaults target Compose, so production must set `DB_PORT: 5432`.
- No data is migrated from SQLite. Do not delete the existing `storage/*.sqlite3` files.
- No deployment. Server addresses in `config/deploy.yml` stay placeholders.
- Style (`CLAUDE.md`): break long chains into one call per line.
- Work on branch `feat/postgresql-compose`. Stage only the files listed by each task.

## Review Focus

- Two concurrent requests make the same User an active Participant: no error 500 (Task 2).
- PostgreSQL returns rows without `order` in an unstable order: lists must not reshuffle after a heartbeat (Task 2).
- The Docker build precompiles assets in production without database variables: it must not fail (Task 3).
- Production would inherit port 5433 and fail to connect (Task 3).
- A second active Participant row for one User is refused by the database itself (Task 1).

---

### Task 1: Local PostgreSQL and test suite

**Files:**
- Create: `compose.yaml`
- Modify: `Gemfile`, `Gemfile.lock`, `config/database.yml`, `db/schema.rb`, `README.md`
- Test: `spec/models/participant_spec.rb`

**Interfaces:**
- Produces: the `DB_*` variables and the database names used by Tasks 3 and 4.

- [ ] **Step 1: Create the branch** — `git switch -c feat/postgresql-compose`.

- [ ] **Step 2: Create `compose.yaml`**

```yaml
services:
  db:
    image: postgres:18
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
    ports:
      - "127.0.0.1:5433:5432"
    volumes:
      - postgres_data:/var/lib/postgresql
    healthcheck:
      test: [ "CMD", "pg_isready", "-U", "postgres" ]
      interval: 5s
      timeout: 5s
      retries: 10

volumes:
  postgres_data:
```

- [ ] **Step 3: Start it** — `docker compose up -d --wait`. Expected: service `db` is `Healthy`.

- [ ] **Step 4: Add `gem "pg", "~> 1.6"` to the `Gemfile`, keep `sqlite3`** — `bundle install`. Expected: success.

- [ ] **Step 5: Replace `config/database.yml`**

```yaml
# Product data: PostgreSQL. Production cache, queue, cable and errors: SQLite.
default: &default
  adapter: postgresql
  encoding: unicode
  host: <%= ENV.fetch("DB_HOST", "localhost") %>
  port: <%= ENV.fetch("DB_PORT", 5433) %>
  username: <%= ENV.fetch("DB_USER", "postgres") %>
  max_connections: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 } %>

local: &local
  <<: *default
  password: <%= ENV.fetch("DB_PASSWORD", "postgres") %>

sqlite: &sqlite
  adapter: sqlite3
  max_connections: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 } %>
  timeout: 5000

development:
  <<: *local
  database: planning_poker_development

# Erased and rebuilt by the test suite.
test:
  <<: *local
  database: planning_poker_test

production:
  primary:
    <<: *default
    # No default and no fetch: the Docker build loads this file without it.
    password: <%= ENV["DB_PASSWORD"] %>
    database: planning_poker_production
  cache:
    <<: *sqlite
    database: storage/production_cache.sqlite3
    migrations_paths: db/cache_migrate
  queue:
    <<: *sqlite
    database: storage/production_queue.sqlite3
    migrations_paths: db/queue_migrate
  cable:
    <<: *sqlite
    database: storage/production_cable.sqlite3
    migrations_paths: db/cable_migrate
  errors:
    <<: *sqlite
    database: storage/production_errors.sqlite3
    migrations_paths: db/errors_migrate
```

- [ ] **Step 6: Rebuild the schema from the migrations** — `rm db/schema.rb && bin/rails db:create db:migrate`. The migrations must run, not the old dump: `letter_thief` uses array columns on PostgreSQL.

Expected: `db/schema.rb` contains `enable_extension`, `array: true`, and `index_participants_on_user_id_active` with `where: "(left_at IS NULL)"`. `git diff db/schema.rb` shows no lost table, column, index or foreign key.

- [ ] **Step 7: Add the database guard test** in `spec/models/participant_spec.rb`

```ruby
it "lets the database refuse a second active Participant for one User" do
  participant = create(:participant)
  duplicate = build(:participant, user: participant.user)

  expect { duplicate.save!(validate: false) }
    .to raise_error(ActiveRecord::RecordNotUnique)
end
```

- [ ] **Step 8: Run everything**

Run: `bundle exec rspec && bundle exec bin/cucumber && bin/rails db:seed`
Expected: 0 failures; seed succeeds. `bin/rails runner 'puts ActiveRecord::Base.connection.adapter_name'` prints `PostgreSQL`.

- [ ] **Step 9: Write the local setup in `README.md`** (replace the template): Ruby 3.4.13; `docker compose up -d --wait`; `bundle install`; `bin/rails db:prepare`; `bin/dev`; test commands; port 5433 and why; `docker compose down` keeps the data, `down -v` erases it; existing SQLite development data is not copied.

- [ ] **Step 10: Commit**

```bash
git add compose.yaml Gemfile Gemfile.lock config/database.yml db/schema.rb README.md \
        spec/models/participant_spec.rb
git commit -m "feat: move product data to PostgreSQL with a Compose database"
```

---

### Task 2: Behaviour that differs on PostgreSQL

**Files:**
- Modify: `app/controllers/join_requests_controller.rb`, `app/controllers/games_controller.rb`
- Test: `spec/requests/join_requests_spec.rb`, `spec/requests/games_spec.rb`

- [ ] **Step 1: Write the failing tests**

In `spec/requests/join_requests_spec.rb`:

```ruby
it "rejects the request when the database refuses a second active Participant" do
  creator = create(:participant, creator: true)
  join_request = create(:join_request, game: creator.game)
  sign_in creator.user
  allow(Participant).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)

  patch accept_join_request_path(join_request)

  expect(response).to redirect_to(game_path(creator.game))
  expect(join_request.reload.status).to eq("rejected")
end
```

In `spec/requests/games_spec.rb`:

```ruby
it "shows the form again when the database refuses the new Game" do
  game_type = create(:game_type)
  sign_in create(:user)
  allow(Participant).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)

  expect { post game_type_games_path(game_type.slug), params: { game: { name: "Sprint" } } }
    .not_to change(Game, :count)
  expect(response).to have_http_status(:unprocessable_entity)
end

it "keeps Participants in arrival order after a heartbeat" do
  viewer = create(:participant, creator: true)
  first = create(:participant, game: viewer.game)
  second = create(:participant, game: viewer.game)
  first.touch
  sign_in viewer.user

  get game_path(viewer.game)

  expect(response.body.index(first.user.email))
    .to be < response.body.index(second.user.email)
end
```

- [ ] **Step 2: Run them** — `bundle exec rspec spec/requests`. Expected: the two `RecordNotUnique` tests FAIL. The ordering test may pass by chance; it guards the `order` added below.

- [ ] **Step 3: Implement**
  - `JoinRequestsController#accept`: rescue `ActiveRecord::RecordNotUnique` together with `RecordInvalid`.
  - `GamesController#create`: also rescue `RecordNotUnique`; add the base error `"Ce nom est déjà pris, ou vous participez déjà à une partie"` and render `:new` with `:unprocessable_entity`.
  - `GamesController#show`: `order(:id)` on `@participants` and `@pending_join_requests`.

- [ ] **Step 4: Run everything** — `bundle exec rspec && bundle exec bin/cucumber`. Expected: 0 failures.

- [ ] **Step 5: Commit**

```bash
git add app/controllers spec/requests
git commit -m "fix: handle unique violations and order lists for PostgreSQL"
```

---

### Task 3: Production image and Kamal

**Files:**
- Modify: `Dockerfile`, `config/deploy.yml`, `.kamal/secrets`, `README.md`

- [ ] **Step 1: `Dockerfile`** — base stage: add `postgresql-client` (keep `sqlite3`). Build stage: add `libpq-dev`.

- [ ] **Step 2: `config/deploy.yml`**
  - `env.secret`: add `DB_PASSWORD`.
  - `env.clear`: add `DB_HOST: planning_poker-db` and `DB_PORT: 5432`; remove the commented `DB_HOST` example.
  - Update the `volumes` comment: SQLite databases and Active Storage files.
  - Replace the commented `accessories` block with:

```yaml
accessories:
  db:
    image: postgres:18
    host: 192.168.0.1
    env:
      secret:
        - POSTGRES_PASSWORD
    directories:
      - data:/var/lib/postgresql
```

No `port:` key: the database is reachable only on the Kamal Docker network.

- [ ] **Step 3: `.kamal/secrets`** — add, with no literal value:

```bash
POSTGRES_PASSWORD=$POSTGRES_PASSWORD
DB_PASSWORD=$POSTGRES_PASSWORD
```

- [ ] **Step 4: Check the Kamal configuration** — `POSTGRES_PASSWORD=dummy bin/kamal config`. Expected: prints the configuration without error. It contacts no server.

- [ ] **Step 5: Build the image** — `docker build -t planning_poker:pg-check .` with no `DB_*` variable. Expected: success.

- [ ] **Step 6: Check the production databases against Compose**

Run: `RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 DB_PASSWORD=postgres bin/rails db:prepare`
Expected: PostgreSQL has `planning_poker_production`; `storage/` has `production_cache`, `production_queue`, `production_cable` and `production_errors` `.sqlite3`; `sqlite3 storage/production_errors.sqlite3 .tables` lists `solid_errors`.

Then remove only what this step created: the `planning_poker_production` database and those four files. First confirm that none of them existed before the step.

- [ ] **Step 7: `README.md`** — add a "Production" section: export `POSTGRES_PASSWORD` on the deploying machine; replace placeholder servers; `bin/kamal setup`; database backups are not set up and are required before real users.

- [ ] **Step 8: Commit**

```bash
git add Dockerfile config/deploy.yml .kamal/secrets README.md
git commit -m "build: run PostgreSQL as a Kamal accessory"
```

---

### Task 4: Continuous integration

**Files:**
- Modify: `.github/workflows/ci.yml` (job `test`)

- [ ] **Step 1: Add to the `test` job**

```yaml
    services:
      postgres:
        image: postgres:18
        env:
          POSTGRES_PASSWORD: postgres
        ports:
          - 5432:5432
        options: >-
          --health-cmd "pg_isready -U postgres"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
    env:
      DB_HOST: localhost
      DB_PORT: 5432
      DB_USER: postgres
      DB_PASSWORD: postgres
```

Remove the commented Redis `services` block.

- [ ] **Step 2: Commit**

```bash
git add .github/workflows/ci.yml
git commit -m "ci: run tests against PostgreSQL 18"
```

- [ ] **Step 3: Verify** — push and open a pull request **only after the user agrees**. Expected: `test`, `lint`, `scan_ruby`, `scan_js` pass.
