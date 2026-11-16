"""Configuración basada en variables de entorno (sin secretos hardcodeados)."""

import logging
import os
from dataclasses import dataclass

import psycopg2
from psycopg2.extensions import connection as PgConnection

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class Settings:
    # Data warehouse (destino)
    postgres_host: str
    postgres_port: int
    postgres_db: str
    postgres_user: str
    postgres_password: str
    # Base OLTP de e-commerce (origen)
    source_host: str
    source_port: int
    source_db: str
    source_user: str
    source_password: str


def _required(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise RuntimeError(f"Variable de entorno requerida no definida: {name}")
    return value


def get_settings() -> Settings:
    """Lee la configuración desde el entorno.

    Solo los valores no sensibles tienen defaults de desarrollo; las
    contraseñas son obligatorias y nunca tienen valor por defecto.
    """
    return Settings(
        postgres_host=os.getenv("POSTGRES_HOST", "postgres"),
        postgres_port=int(os.getenv("POSTGRES_PORT", "5432")),
        postgres_db=os.getenv("POSTGRES_DB", "warehouse"),
        postgres_user=os.getenv("POSTGRES_USER", "airflow"),
        postgres_password=_required("POSTGRES_PASSWORD"),

        source_host=os.getenv("SOURCE_POSTGRES_HOST", "source-db"),
        source_port=int(os.getenv("SOURCE_POSTGRES_PORT", "5432")),
        source_db=os.getenv("SOURCE_POSTGRES_DB", "ecommerce"),
        source_user=os.getenv("SOURCE_POSTGRES_USER", "ecommerce"),
        source_password=_required("SOURCE_POSTGRES_PASSWORD"),
    )


def get_connection(settings: Settings | None = None) -> PgConnection:
    """Abre una conexión psycopg2 contra el data warehouse (destino)."""
    settings = settings or get_settings()
    return psycopg2.connect(
        host=settings.postgres_host,
        port=settings.postgres_port,
        dbname=settings.postgres_db,
        user=settings.postgres_user,
        password=settings.postgres_password,
    )


def get_source_connection(settings: Settings | None = None) -> PgConnection:
    """Abre una conexión psycopg2 de solo lectura contra la base OLTP (origen)."""
    settings = settings or get_settings()
    conn = psycopg2.connect(
        host=settings.source_host,
        port=settings.source_port,
        dbname=settings.source_db,
        user=settings.source_user,
        password=settings.source_password,
    )
    conn.set_session(readonly=True)
    return conn
