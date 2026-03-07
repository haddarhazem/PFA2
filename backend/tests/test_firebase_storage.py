"""
Simple test for Firebase Storage Service
Run: pytest tests/test_firebase_storage.py
"""

from app.services.firebase_storage_service import FirebaseStorageService
from app.firebase_config import FirebaseConfig
from io import BytesIO
import pytest

@pytest.fixture(scope="session", autouse=True)
def initialize_firebase():
    """Initialize Firebase before running tests"""
    FirebaseConfig.initialize()
    yield

def test_file_validation():
    """Test file size and type validation"""
    service = FirebaseStorageService()
    
    # Test: File too large (should raise ValueError)
    large_file = BytesIO(b'0' * (11 * 1024 * 1024))  # 11MB
    try:
        service._validate_file(large_file, "test.jpg")
        assert False, "Should have raised ValueError"
    except ValueError as e:
        assert "too large" in str(e)
    
    # Test: Invalid extension (should raise ValueError)
    invalid_file = BytesIO(b'test data')
    try:
        service._validate_file(invalid_file, "test.txt")
        assert False, "Should have raised ValueError"
    except ValueError as e:
        assert "Unsupported file type" in str(e)
    
    print("✅ Validation tests passed")

if __name__ == "__main__":
    test_file_validation()