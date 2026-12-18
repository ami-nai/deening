from pydantic_settings import BaseSettings
from sqlalchemy.engine import URL, make_url

# Query options that say how to use TLS. Hosts write them for libpq
# (`sslmode`, `channel_binding`); asyncpg takes `ssl` instead.
_TLS_OPTIONS = ("sslmode", "ssl", "channel_binding")


def database_urls(raw: str) -> tuple[URL, URL]:
    """The app's (asyncpg) and migrations' (psycopg2) URLs from one PostgreSQL
    URL, such as one copied from Neon or Render
    (`postgresql://...?sslmode=require&channel_binding=require`)."""
    url = make_url(raw)
    tls = url.query.get("sslmode") or url.query.get("ssl")
    base = url.set(query={k: v for k, v in url.query.items() if k not in _TLS_OPTIONS})
    app_url = base.set(drivername="postgresql+asyncpg")
    migration_url = base.set(drivername="postgresql+psycopg2")
    if tls:
        app_url = app_url.update_query_dict({"ssl": tls})
        migration_url = migration_url.update_query_dict({"sslmode": tls})
    return app_url, migration_url


class Settings(BaseSettings):
    DATABASE_URL: str
    # Reserved for background jobs (reminders, leaderboard); nothing uses it yet.
    REDIS_URL: str | None = None
    SECRET_KEY: str
    ALGORITHM: str = "HS256"
    # Short-lived; the app refreshes it automatically with the refresh token.
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    REFRESH_TOKEN_EXPIRE_DAYS: int = 90
    ENVIRONMENT: str = "development"
    # Comma-separated browser origins allowed by CORS, e.g.
    # "https://app.example.com,https://admin.example.com". The mobile app does
    # not need CORS. Empty means no cross-origin access, except in development,
    # where any origin is allowed.
    CORS_ORIGINS: str = ""

    # City search: configure the customer endpoint/key for commercial use.
    GEOCODING_URL: str = "https://geocoding-api.open-meteo.com/v1/search"
    GEOCODING_API_KEY: str | None = None

    # Recovery email through Resend. Without both, the server still runs and
    # password recovery says it is unavailable.
    RESEND_API_KEY: str | None = None
    EMAIL_FROM: str | None = None

    #Recovery code expiry
    RECOVERY_CODE_EXPIRE_MINUTES: int = 15

    class Config: 
        env_file = ".env"

    @property
    def email_enabled(self) -> bool:
        return bool(self.RESEND_API_KEY and self.EMAIL_FROM)

    @property
    def app_database_url(self) -> URL:
        return database_urls(self.DATABASE_URL)[0]

    @property
    def migration_database_url(self) -> URL:
        return database_urls(self.DATABASE_URL)[1]

    @property
    def cors_origins(self) -> list[str]:
        origins = [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]
        if not origins and self.ENVIRONMENT == "development":
            return ["*"]
        return origins

settings = Settings()
