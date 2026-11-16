# Base image: official Apache Airflow 2.9.1 with Python 3.11 preinstalled.
# Pinning the exact version keeps builds reproducible.
FROM apache/airflow:2.9.1-python3.11

# Switch to root because installing system packages requires elevated privileges.
# The Airflow image runs as the non-root "airflow" user by default.
USER root

# Install OS-level build dependencies in a single RUN (one image layer):
#   - gcc:        C compiler, needed to build Python packages with C extensions
#   - libpq-dev:  PostgreSQL client headers, needed to build psycopg2
# Flags and cleanup:
#   - --no-install-recommends: skips optional packages to keep the image small
#   - apt-get clean + rm -rf /var/lib/apt/lists/*: delete the apt cache so it
#     doesn't bloat the layer
# Chaining with && ensures the build fails if any step fails, and combining
# update + install avoids stale-cache problems.
RUN apt-get update \
&& apt-get install -y --no-install-recommends gcc libpq-dev \
&& apt-get clean \
&& rm -rf /var/lib/apt/lists/*

# Drop back to the unprivileged "airflow" user.
# Running as non-root is a security best practice, and Airflow expects it.
USER airflow

# Copy the Python dependency list into the image.
# Done as its own step before the pip install so Docker can cache the install
# layer: it only reruns when requirements.txt changes.
COPY requirements.txt /requirements.txt

# Install the project's Python dependencies.
#   - --no-cache-dir: don't keep pip's download cache, which keeps the image smaller
RUN pip install --no-cache-dir -r /requirements.txt

# Set the working directory for subsequent instructions and for the running
# container. /opt/airflow is Airflow's home directory (dags, logs, and config
# live under it).
WORKDIR /opt/airflow
