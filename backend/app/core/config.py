from pydantic_settings import BaseSettings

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

    #Resend email
    RESEND_API_KEY: str
    EMAIL_FROM: str = "amishahriar27@gmail.com"

    #Recovery code expiry
    RECOVERY_CODE_EXPIRE_MINUTES: int = 15

    class Config: 
        env_file = ".env"

    @property
    def cors_origins(self) -> list[str]:
        origins = [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]
        if not origins and self.ENVIRONMENT == "development":
            return ["*"]
        return origins

settings = Settings()
