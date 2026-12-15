from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "Healora API"
    app_env: str = "development"
    api_v1_prefix: str = "/api/v1"
    database_url: str = "sqlite+aiosqlite:///./healora_dev.db"
    jwt_secret: str = "healora-dev-secret-change-in-production-32chars"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 60
    refresh_token_expire_days: int = 14
    cors_origins: str = "*"
    google_client_id: str = ""

    # Public backend URL used inside password-reset email links
    public_base_url: str = "https://mediconnect-e922.onrender.com"

    # Optional real email transport (Gmail/SMTP, Resend, or Brevo)
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_from_email: str = ""
    resend_api_key: str = ""
    brevo_api_key: str = ""

    # Optional Supabase Storage bucket persistence for medical record attachments
    supabase_url: str = ""
    supabase_service_role_key: str = ""
    supabase_storage_bucket: str = "medical-records"

    @property
    def has_supabase_storage(self) -> bool:
        return bool(
            self.supabase_url.strip()
            and self.supabase_service_role_key.strip()
            and self.supabase_storage_bucket.strip()
        )

    @property
    def cors_origin_list(self) -> list[str]:
        if self.cors_origins.strip() == "*":
            return ["*"]
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def google_client_id_list(self) -> list[str]:
        return [c.strip() for c in self.google_client_id.split(",") if c.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
