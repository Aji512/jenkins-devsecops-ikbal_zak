FROM python:3.13-slim

# Mises à jour de sécurité du système de base
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY requirements.txt .
# On installe les dépendances, puis on retire pip/setuptools/wheel : ils ne servent pas à
# l'exécution et pip embarque un vieux morceau de setuptools (70.3.0) signalé par Trivy
# (CVE-2025-47273). Moins d'outils dans l'image = moins de surface d'attaque.
RUN pip install --no-cache-dir -r requirements.txt \
    && pip uninstall -y pip setuptools wheel \
    && rm -rf /usr/local/lib/python3.13/ensurepip \
    && useradd -u 10001 -m appuser
COPY app.py .

# Jamais root dans le conteneur
USER 10001
EXPOSE 8000
CMD ["gunicorn", "-b", "0.0.0.0:8000", "--access-logfile", "-", "app:app"]
