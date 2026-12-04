# ---- builder: install production deps into an isolated venv ----
FROM python:3.12-slim AS builder

WORKDIR /app

RUN python -m venv /venv
ENV PATH="/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# ---- test: add dev deps, copy source, run the test suite ----
FROM builder AS test

COPY requirements-dev.txt .
RUN pip install --no-cache-dir -r requirements-dev.txt

COPY . .
RUN python -m pytest -q

# ---- runtime: lean image with only what is needed to run ----
FROM python:3.12-slim AS runtime

# Versión de la release, inyectada por el pipeline (docker build --build-arg APP_VERSION=x.y.z)
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}
LABEL org.opencontainers.image.version=${APP_VERSION}

WORKDIR /app

COPY --from=builder /venv /venv
ENV PATH="/venv/bin:$PATH"

COPY main.py .

# Seguridad: no correr como root. El usuario no tiene shell ni home y los
# archivos quedan de root, por lo que el proceso no puede modificar el código.
RUN useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin appuser
USER appuser

EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
