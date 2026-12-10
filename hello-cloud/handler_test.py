try:
    from .handler import handle
except ImportError:
    from handler import handle


def test_handle_returns_expected_payload():
    """Verify handler returns HTTP 200 with expected JSON metadata."""
    response = handle(event=None, context=None)

    assert response["statusCode"] == 200
    assert response["headers"]["Content-Type"] == "application/json"
    assert response["body"] == {
        "message": "Hello from Serverless Computing!",
        "platform": "OpenFaaS",
        "orchestration": "Kubernetes",
        "function": "hello-cloud",
    }
