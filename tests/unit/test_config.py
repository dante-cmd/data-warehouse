"""Tests unitarios de la configuración por variables de entorno."""

import pytest

from src.utils.config import get_settings

_ENV_VARS = [
    "POSTGRES_HOST", "POSTGRES_PORT", "POSTGRES_DB", "POSTGRES_USER", "POSTGRES_PASSWORD",
    "SOURCE_POSTGRES_HOST", "SOURCE_POSTGRES_PORT", "SOURCE_POSTGRES_DB",
    "SOURCE_POSTGRES_USER", "SOURCE_POSTGRES_PASSWORD",
]


@pytest.fixture
def env(monkeypatch):
    for var in _ENV_VARS:
        monkeypatch.delenv(var, raising=False)
    monkeypatch.setenv("POSTGRES_PASSWORD", "secret")
    monkeypatch.setenv("SOURCE_POSTGRES_PASSWORD", "source-secret")
    return monkeypatch


def test_get_settings_with_defaults(env):
    settings = get_settings()

    assert settings.postgres_host == "postgres"
    assert settings.postgres_port == 5432
    assert settings.postgres_db == "warehouse"
    assert settings.postgres_user == "airflow"
    assert settings.postgres_password == "secret"
    assert settings.source_host == "source-db"
    assert settings.source_port == 5432
    assert settings.source_db == "ecommerce"
    assert settings.source_user == "ecommerce"
    assert settings.source_password == "source-secret"


def test_get_settings_missing_warehouse_password_raises(monkeypatch):
    for var in _ENV_VARS:
        monkeypatch.delenv(var, raising=False)
    with pytest.raises(RuntimeError, match="POSTGRES_PASSWORD"):
        get_settings()


def test_get_settings_missing_source_password_raises(monkeypatch):
    for var in _ENV_VARS:
        monkeypatch.delenv(var, raising=False)
    monkeypatch.setenv("POSTGRES_PASSWORD", "secret")
    with pytest.raises(RuntimeError, match="SOURCE_POSTGRES_PASSWORD"):
        get_settings()


def test_get_settings_from_env(env):
    env.setenv("POSTGRES_HOST", "dwh.internal")
    env.setenv("SOURCE_POSTGRES_HOST", "oltp.internal")
    env.setenv("SOURCE_POSTGRES_PORT", "5544")

    settings = get_settings()
    assert settings.postgres_host == "dwh.internal"
    assert settings.source_host == "oltp.internal"
    assert settings.source_port == 5544
