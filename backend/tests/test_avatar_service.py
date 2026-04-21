"""
Tests for the AvatarStorageService.

Validates Firebase avatar upload with binary data, deletion, and URL construction.
Supports both JPEG and PNG formats.
"""

import pytest
import uuid
from unittest.mock import MagicMock, patch
from io import BytesIO

from app.services.avatar_service import AvatarStorageService


# --- Fixtures ---

@pytest.fixture
def mock_storage_bucket():
    """Mock Firebase Storage bucket."""
    bucket = MagicMock()
    return bucket


@pytest.fixture
def mock_blob():
    """Mock Firebase Storage blob."""
    blob = MagicMock()
    blob.public_url = "https://firebasestorage.googleapis.com/v0/b/my-project-invoices/o/avatars%2Ftest-user-id.jpg?alt=media"
    return blob


@pytest.fixture
def avatar_service(mock_storage_bucket):
    """Fixture for AvatarStorageService with mocked bucket."""
    with patch('app.services.avatar_service.get_storage_bucket', return_value=mock_storage_bucket):
        service = AvatarStorageService()
        service.bucket = mock_storage_bucket
        return service


# --- Test Data ---

TEST_USER_ID = str(uuid.uuid4())

# Minimal valid JPEG header (1x1 pixel JPEG)
MINIMAL_JPEG_DATA = bytes([
    0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
    0x01, 0x01, 0x00, 0x48, 0x00, 0x48, 0x00, 0x00, 0xFF, 0xDB, 0x00, 0x43,
    0x00, 0x08, 0x06, 0x06, 0x07, 0x06, 0x05, 0x08, 0x07, 0x07, 0x07, 0x09,
    0x09, 0x08, 0x0A, 0x0C, 0x14, 0x0D, 0x0C, 0x0B, 0x0B, 0x0C, 0x19, 0x12,
    0x13, 0x0F, 0x14, 0x1D, 0x1A, 0x1F, 0x1E, 0x1D, 0x1A, 0x1C, 0x1C, 0x20,
    0x24, 0x2E, 0x27, 0x20, 0x22, 0x2C, 0x23, 0x1C, 0x1C, 0x28, 0x37, 0x29,
    0x2C, 0x30, 0x31, 0x34, 0x34, 0x34, 0x1F, 0x27, 0x39, 0x3D, 0x38, 0x32,
    0x3C, 0x2E, 0x33, 0x34, 0x32, 0xFF, 0xC0, 0x00, 0x0B, 0x08, 0x00, 0x01,
    0x00, 0x01, 0x01, 0x01, 0x11, 0x00, 0xFF, 0xC4, 0x00, 0x1F, 0x00, 0x00,
    0x01, 0x05, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
    0x09, 0x0A, 0x0B, 0xFF, 0xC4, 0x00, 0xB5, 0x10, 0x00, 0x02, 0x01, 0x03,
    0x03, 0x02, 0x04, 0x03, 0x05, 0x05, 0x04, 0x04, 0x00, 0x00, 0x01, 0x7D,
    0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06,
    0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xA1, 0x08,
    0x23, 0x42, 0xB1, 0xC1, 0x15, 0x52, 0xD1, 0xF0, 0x24, 0x33, 0x62, 0x72,
    0x82, 0x09, 0x0A, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x25, 0x26, 0x27, 0x28,
    0x29, 0x2A, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x43, 0x44, 0x45,
    0x46, 0x47, 0x48, 0x49, 0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
    0x5A, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x73, 0x74, 0x75,
    0x76, 0x77, 0x78, 0x79, 0x7A, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
    0x8A, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9A, 0xA2, 0xA3,
    0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6,
    0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7, 0xC8, 0xC9,
    0xCA, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA, 0xE1, 0xE2,
    0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA, 0xF1, 0xF2, 0xF3, 0xF4,
    0xF5, 0xF6, 0xF7, 0xF8, 0xF9, 0xFA, 0xFF, 0xDA, 0x00, 0x08, 0x01, 0x01,
    0x00, 0x00, 0x3F, 0x00, 0xFB, 0xD3, 0xFF, 0xD9
])

# Minimal valid PNG header (1x1 pixel PNG)
MINIMAL_PNG_DATA = bytes([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
    0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0x99, 0x63, 0xF8, 0x0F, 0x00, 0x00,
    0x01, 0x01, 0x00, 0x05, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
    0xAE, 0x42, 0x60, 0x82
])

INVALID_DATA = b"not an image"


# --- Tests: upload_avatar ---

def test_upload_avatar_jpeg_success(avatar_service, mock_storage_bucket, mock_blob):
    """Test successful avatar upload with JPEG format."""
    mock_storage_bucket.blob.return_value = mock_blob
    
    result = avatar_service.upload_avatar(TEST_USER_ID, MINIMAL_JPEG_DATA)
    
    # Verify Firebase operations - blob is called twice (once for delete, once for upload)
    assert mock_storage_bucket.blob.call_count == 2
    mock_storage_bucket.blob.assert_any_call(f"avatars/{TEST_USER_ID}.jpg")
    mock_blob.upload_from_file.assert_called_once()
    # Note: make_public() is no longer called when uniform bucket-level access is enabled
    # Public access is controlled at the bucket level instead
    
    # Verify return value is a URL
    assert result == mock_blob.public_url
    assert "firebasestorage.googleapis.com" in result
    assert "alt=media" in result


def test_upload_avatar_png_success(avatar_service, mock_storage_bucket, mock_blob):
    """Test successful avatar upload with PNG format."""
    mock_storage_bucket.blob.return_value = mock_blob
    
    result = avatar_service.upload_avatar(TEST_USER_ID, MINIMAL_PNG_DATA)
    
    # Verify PNG extension is used
    assert mock_storage_bucket.blob.call_count == 2
    mock_storage_bucket.blob.assert_any_call(f"avatars/{TEST_USER_ID}.png")
    
    # Verify return value
    assert result == mock_blob.public_url
    assert "firebasestorage.googleapis.com" in result


def test_upload_avatar_invalid_format(avatar_service):
    """Test upload with invalid image format raises error."""
    with pytest.raises(ValueError, match="Invalid image data"):
        avatar_service.upload_avatar(TEST_USER_ID, INVALID_DATA)


def test_upload_avatar_size_limit(avatar_service):
    """Test upload exceeding size limit raises error."""
    # Create data larger than 5MB limit
    large_data = b"x" * (6 * 1024 * 1024)
    
    with pytest.raises(ValueError, match="exceeds limit"):
        avatar_service.upload_avatar(TEST_USER_ID, large_data)


# --- Tests: _delete_old_avatar ---

def test_delete_old_avatar_jpg(avatar_service, mock_storage_bucket, mock_blob):
    """Test successful deletion of old .jpg avatar."""
    mock_storage_bucket.blob.return_value = mock_blob
    mock_blob.exists.return_value = True
    
    avatar_service._delete_old_avatar(TEST_USER_ID)
    
    # First call checks .jpg
    assert mock_storage_bucket.blob.call_count >= 1
    mock_blob.delete.assert_called()


def test_delete_old_avatar_png(avatar_service, mock_storage_bucket, mock_blob):
    """Test deletion tries both .jpg and .png extensions."""
    mock_storage_bucket.blob.return_value = mock_blob
    mock_blob.exists.side_effect = [False, True]  # First .jpg doesn't exist, .png does
    
    avatar_service._delete_old_avatar(TEST_USER_ID)
    
    # Should try both extensions
    assert mock_storage_bucket.blob.call_count == 2
    mock_blob.delete.assert_called_once()


# --- Tests: _detect_image_format ---

def test_detect_jpeg_format(avatar_service):
    """Test JPEG format detection."""
    format_name, extension = avatar_service._detect_image_format(MINIMAL_JPEG_DATA)
    
    assert format_name == "JPEG"
    assert extension == "jpg"


def test_detect_png_format(avatar_service):
    """Test PNG format detection."""
    format_name, extension = avatar_service._detect_image_format(MINIMAL_PNG_DATA)
    
    assert format_name == "PNG"
    assert extension == "png"


def test_detect_invalid_format(avatar_service):
    """Test detection of invalid image format."""
    with pytest.raises(ValueError, match="Invalid image data"):
        avatar_service._detect_image_format(INVALID_DATA)


# --- Tests: get_avatar_url ---

def test_get_avatar_url_jpg(avatar_service):
    """Test avatar URL construction for JPEG."""
    result = avatar_service.get_avatar_url(TEST_USER_ID, "jpg")
    
    assert "avatars" in result
    assert TEST_USER_ID in result
    assert ".jpg" in result or "%2F" in result  # URL encoded slash
    assert "firebasestorage.googleapis.com" in result
    assert "alt=media" in result


def test_get_avatar_url_png(avatar_service):
    """Test avatar URL construction for PNG."""
    result = avatar_service.get_avatar_url(TEST_USER_ID, "png")
    
    assert "avatars" in result
    assert TEST_USER_ID in result
    assert ".png" in result or "%2F" in result
    assert "firebasestorage.googleapis.com" in result
