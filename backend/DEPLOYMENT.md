# Always-on backend

Deploy the backend container and a persistent PostgreSQL database to a hosting
account. The host must provide HTTPS and keep the service running (disable idle
sleep where applicable). No ADB or phone VPN is needed for API access.

## Build and configure

Build from the backend directory:

```sh
docker build -t deening-api .
```

Configure these values in the host's secret/environment settings, not in the image:

- `DATABASE_URL`: the PostgreSQL connection string as the host gives it, e.g.
  `postgresql://USER:PASSWORD@HOST/DATABASE?sslmode=require`. `postgres://`, `postgresql+asyncpg://`,
  `sslmode` and `ssl` are all accepted; the backend derives the asyncpg (app) and
  psycopg2 (migrations) forms itself. URL-encode credentials.
- `SECRET_KEY`: a strong, randomly generated signing secret, stable across restarts.
- `ENVIRONMENT`: `production`.
- `RESEND_API_KEY` and `EMAIL_FROM` (optional): the Resend key and a sender on a
  domain verified there. Without both, password recovery answers 503 "isn't available yet".
- `RUN_MIGRATIONS` (optional): `true` runs `alembic upgrade head` before the server
  starts. Use it only with a single instance (e.g. Render's free plan, see `render.yaml`).
- `CORS_ORIGINS` (optional): comma-separated browser origins allowed to call the
  API. The mobile app does not need CORS; leave it empty unless a web client is added.
- `FORWARDED_ALLOW_IPS`: the address of the host's reverse proxy (or `*` if only the
  proxy can reach the container). Uvicorn then uses the real client IP from
  `X-Forwarded-For`, which the auth rate limits depend on; without it every user
  shares the proxy's limit.
- `REDIS_URL` (optional): reserved for future background jobs; nothing uses it yet.
- `PORT`: supplied by the host; defaults to `8000`.

The image excludes local environment files and runs as an unprivileged user.

## Release

Run `alembic upgrade head` once as the release/pre-deploy command against the
configured database, before starting the new application version. Do not run
migrations concurrently in every replica. Both migrations and the application
use `DATABASE_URL`; migrations use the synchronous PostgreSQL driver.

Run a single application process. Auth rate limits are counted in memory per
process; move them to Redis before adding workers or replicas.

Use `/health` as the HTTP health check. It checks the application process, not
its database. Also verify authentication and prayer reads/writes after deployment.
Enable database backups and test restores before relying on the service for real data.

## Point the Flutter app at HTTPS

```sh
flutter build apk --dart-define=BASEURL=https://YOUR_API_HOST
```

`BASEURL` must be the origin without `/api/v1`; the client adds endpoint paths.
The compile-time value overrides the existing `.env` value. Rebuild and install
the app after changing it. The API then works over Wi-Fi or mobile data while
the hosted service is available, independently of the development computer.

Hosting account, budget, public hostname, deployment, and device verification
are still required; these files do not create cloud resources.

### City search provider

The authenticated `/api/v1/users/locations/search?q=...` endpoint uses Open-Meteo geocoding with an eight-second timeout. It sends the entered city name, not account identifiers or saved coordinates. Results include a validated IANA timezone.

`GEOCODING_URL` defaults to `https://geocoding-api.open-meteo.com/v1/search`. For commercial use, configure the provider's customer endpoint and `GEOCODING_API_KEY` according to the [Open-Meteo geocoding documentation](https://open-meteo.com/en/docs/geocoding-api). The frontend includes Open-Meteo/GeoNames attribution. Existing saved locations and GPS updates do not depend on city search availability.

Location mode/freshness is stored per account on each device; the account's coordinates/timezone remain on the backend. Multiple devices signed into the same account share the last saved server location.
