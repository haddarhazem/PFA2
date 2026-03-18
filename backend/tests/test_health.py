import pytest
from fastapi.testclient import TestClient
from unittest.mock import AsyncMock

from app.main import app
from app.database import get_db

# --- Fixtures ---

@pytest.fixture
def mock_db_session():
    """Fixture to mock the AsyncSession."""
    return AsyncMock()

# --- Test Cases ---

def test_health_check_success(mock_db_session):
    """Test 200 OK: Database is reachable."""
    app.dependency_overrides[get_db] = lambda: mock_db_session
    
    client = TestClient(app)
    response = client.get("/api/v1/health")
    
    assert response.status_code == 200
    assert response.json() == {"status": "healthy", "database": "connected"}
    
    mock_db_session.execute.assert_called_once()
    app.dependency_overrides.clear()

def test_health_check_failure(mock_db_session):
    """Test 503 Service Unavailable: Database is unreachable."""
    mock_db_session.execute.side_effect = Exception("DB Connection Lost")
    app.dependency_overrides[get_db] = lambda: mock_db_session
    
    client = TestClient(app)
    response = client.get("/api/v1/health")
    
    assert response.status_code == 503
    assert response.json()["detail"] == "Database connection failed"
    
    app.dependency_overrides.clear()