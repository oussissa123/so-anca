"""Configuration de l'application (variables d'environnement, préfixe GSF_)."""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="GSF_", env_file=".env", extra="ignore")

    env: str = "dev"  # dev | staging | prod
    database_url: str = "sqlite:///./data/dev.db"
    redis_url: str = "redis://localhost:6379/0"
    celery_eager: bool = True  # exécute les tâches de fond en ligne (dev, tests)

    # Secrets (SEC-10 : jamais dans le code en prod — valeurs de dev uniquement)
    jwt_secret: str = "dev-jwt-secret-change-me-0123456789abcdef"
    phone_pepper: str = "dev-phone-pepper-change-me"
    phone_key_b64: str = "ZGV2LWtleS1kZXYta2V5LWRldi1rZXktZGV2LWtleTE="  # 32 octets base64 (AES-256)
    export_salt: str = "dev-export-salt-change-me"

    access_token_minutes: int = 15
    refresh_token_days: int = 30
    backoffice_token_minutes: int = 60

    # Code de connexion à usage unique, envoyé par e-mail (SEC-02)
    otp_ttl_seconds: int = 300
    otp_max_attempts: int = 5
    otp_max_per_email: int = 3  # par fenêtre
    otp_max_per_ip: int = 20
    otp_window_seconds: int = 600
    otp_debug_return_code: bool = True  # renvoie le code dans la réponse (dev uniquement)
    email_provider: str = "console"  # console | smtp
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_security: str = "starttls"  # starttls | ssl | none
    mail_from: str = "Sonanca <no-reply@sonanca.oussissa.com>"

    backoffice_totp_required: bool = True
    backoffice_ip_allowlist: str = ""  # liste séparée par des virgules, vide = pas de filtre

    # Stockage objet (S3) ; vide = système de fichiers local
    s3_endpoint: str = ""
    s3_bucket: str = "gao-senni"
    s3_access_key: str = ""
    s3_secret_key: str = ""
    s3_region: str = "us-east-1"
    local_storage_dir: str = "./data/storage"

    fcm_credentials_file: str = ""
    fasttext_model_path: str = ""  # lid.176.ftz facultatif

    cors_origins: str = "*"
    min_app_version: str = "1.0.0"
    support_whatsapp: str = "https://wa.me/22300000000"
    sentry_dsn: str = ""

    @property
    def is_prod(self) -> bool:
        return self.env == "prod"


@lru_cache
def get_settings() -> Settings:
    return Settings()
