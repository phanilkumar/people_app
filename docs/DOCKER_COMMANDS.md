## Docker Commands – Ecommerce App

All commands run from project root:

```bash
cd /Users/phanindra/Documents/ecommerce_app
```

### Start / Stop / Status

- Start all services:
```bash
docker compose up -d
```
- Start only web:
```bash
docker compose up -d web
```
- Stop all:
```bash
docker compose down
```
- Stop and remove volumes (fresh DB):
```bash
docker compose down -v
```
- Status:
```bash
docker compose ps
```
- Remove orphans:
```bash
docker compose up -d --remove-orphans
```
- Helper script (alternative):
```bash
./docker-dev.sh start|stop|restart|logs|shell|console|migrate|seed|test|build|clean
```

### Logs

- Web logs (follow):
```bash
docker compose logs -f web
```
- DB logs (follow):
```bash
docker compose logs -f db
```
- Snapshot:
```bash
docker compose logs --tail=200 web
```

### Shells and Console

- Bash in web container:
```bash
docker compose exec web bash
```
- Rails console:
```bash
docker compose exec web bundle exec rails console
```
- One-off shell (if web not running):
```bash
docker compose run --rm web bash
```

### Rails Tasks

- Prepare DB:
```bash
docker compose exec web bundle exec rails db:prepare
```
- Migrate:
```bash
docker compose exec web bundle exec rails db:migrate
```
- Seed:
```bash
docker compose exec web bundle exec rails db:seed
```
- Routes:
```bash
docker compose exec web bundle exec rails routes
```

### Bundler / Gems

- Install gems (web running):
```bash
docker compose exec web bundle install
```
- Install gems (web not running):
```bash
docker compose run --rm web bundle install
```
- Verify gems:
```bash
docker compose exec web bundle check
```

### Build / Rebuild

- Build web image:
```bash
docker compose build web
```
- Build without cache:
```bash
docker compose build --no-cache web
```
- Restart web:
```bash
docker compose restart web
```

### Database (psql)

- Psql into DB service:
```bash
docker compose exec db psql -U postgres -d ecommerce_app_development
```
- Describe a table (detailed columns, indexes, defaults) — example for `users`:
```bash
docker compose exec db psql -U postgres -d ecommerce_app_development -c '\d+ users'
```
- Dump schema:
```bash
docker compose exec web bundle exec rails db:schema:dump
```

### Health Checks

- From host:
```bash
curl -I http://localhost:3000
```

### Troubleshooting

- Free port 3000 on host:
```bash
lsof -ti tcp:3000 | xargs kill -TERM
```
- Missing gems at boot:
```bash
docker compose run --rm web bundle install
docker compose up -d web
```
- DB hostname inside Docker is `db`. Check services:
```bash
docker compose ps
docker compose logs -f db
```

### Worker Service

- Start worker:
```bash
docker compose up -d worker
```
- Stop worker:
```bash
docker compose stop worker
```
- Remove worker (and its container):
```bash
docker compose rm -sf worker
```
- Logs (follow):
```bash
docker compose logs -f worker
```
- Shell in worker container:
```bash
docker compose exec worker bash
```
- One-off run (if worker not running):
```bash
docker compose run --rm worker bash -lc "bundle exec rails solid_queue:start"
```
- Restart worker:
```bash
docker compose restart worker
```
- Build/rebuild worker image:
```bash
docker compose build worker
```

Note: The app uses Solid Queue. The default worker command is typically:
```bash
bundle exec rails solid_queue:start
```

If the `worker` service is not defined, add something like this to `docker-compose.yml`:
```yaml
services:
  worker:
    build:
      context: .
      dockerfile: Dockerfile.dev
    command: bundle exec rails solid_queue:start
    volumes:
      - .:/app
      - bundle_cache:/usr/local/bundle
    environment:
      - RAILS_ENV=development
      - DATABASE_URL=postgres://postgres:password@db:5432/ecommerce_app_development
    depends_on:
      - db
```

### Clean and rebuild from scratch

```bash
cd /Users/phanindra/Documents/ecommerce_app

# Stop and remove containers, networks, and volumes
docker compose down -v --remove-orphans

# Prune unused Docker data (images, containers, build cache)
docker system prune -af

docker volume prune -f

# Rebuild images without cache and start services
docker compose build --no-cache web

docker compose up -d db web

# Install gems into fresh volume and prepare the database
docker compose run --rm web bundle install

docker compose run --rm web bash -lc "bin/rails db:prepare"
```
