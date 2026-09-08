"""Configuración de logging para los procesos del pipeline."""

import logging


def configure_logging(level: int = logging.INFO) -> None:
    """Configura logging estándar si aún no hay handlers definidos."""
    if logging.getLogger().handlers:
        return
    logging.basicConfig(
        level=level,
        format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    )
