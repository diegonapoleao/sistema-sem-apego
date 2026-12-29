from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+psycopg://banda:banda@localhost:5432/ritmo_da_banda"
    jwt_secret: str
    access_token_minutes: int = 720
    web_origins: str = "http://localhost:5500,http://127.0.0.1:5500"
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")


settings = Settings()
