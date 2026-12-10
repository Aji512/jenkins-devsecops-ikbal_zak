"""Petite application web de démonstration pour la chaîne Jenkins DevSecOps."""
import os

from flask import Flask
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

app = Flask(__name__)

VERSION = os.environ.get("APP_VERSION", "dev")

REQUESTS = Counter(
    "app_requests_total",
    "Nombre de requêtes reçues par l'application",
    ["endpoint"],
)


@app.get("/")
def index():
    REQUESTS.labels(endpoint="/").inc()
    return {"message": "DevSecOps Jenkins", "version": VERSION}


@app.get("/health")
def health():
    REQUESTS.labels(endpoint="/health").inc()
    return {"status": "ko"}


@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
