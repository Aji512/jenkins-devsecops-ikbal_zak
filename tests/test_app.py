from app import app


def test_health():
    response = app.test_client().get("/health")
    assert response.status_code == 200
    assert response.json["status"] == "ok"


def test_index():
    response = app.test_client().get("/")
    assert response.status_code == 200
    assert response.json["message"] == "DevSecOps Jenkins"


def test_metrics():
    app.test_client().get("/health")
    response = app.test_client().get("/metrics")
    assert response.status_code == 200
    assert b"app_requests_total" in response.data
