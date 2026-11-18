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

- `DATABASE_URL`: `postgresql+asyncpg://USER:PASSWORD@HOST:5432/DATABASE`
  (URL-encode credentials; configure database TLS as required by your host).
- `SECRET_KEY`: a strong, randomly generated signing secret, stable across restarts.
- `ENVIRONMENT`: `production`.
- `RESEND_API_KEY`: your email provider API key.
- `EMAIL_FROM`: an authorized sender for recovery emails.
- `REDIS_URL`: required by current settings, but no application code currently uses
  Redis. `redis://localhost:6379/0` is sufficient until background tasks are added.
- `PORT`: supplied by the host; defaults to `8000`.

The image excludes local environment files and runs as an unprivileged user.

## Release

Run `alembic upgrade head` once as the release/pre-deploy command against the
configured database, before starting the new application version. Do not run
migrations concurrently in every replica. Both migrations and the application
use `DATABASE_URL`; migrations use the synchronous PostgreSQL driver.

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
