from pydantic_settings import BaseSettings


class PostgresSettings(BaseSettings):
    DATABASE_URL: str = "postgresql+asyncpg://app:app@postgres:5432/appdb"
    RETENTION_DAYS: int = 15


# core.py composes every module's app_settings into the app-wide Settings.
app_settings = PostgresSettings
