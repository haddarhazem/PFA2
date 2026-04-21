"""
Avatar Storage Service
Handles avatar uploads and deletions in Firebase Storage
"""

import io
from PIL import Image
from app.firebase_config import get_storage_bucket
from app.utils.logger import logger


class AvatarStorageService:
    """
    Service for avatar operations in Firebase Storage
    Stores avatars at: avatars/{user_id}.{jpg|png} (public URL)
    Supports JPEG and PNG formats
    """

    AVATAR_PATH_PREFIX = "avatars"
    MAX_AVATAR_SIZE = 5 * 1024 * 1024  # 5MB
    SUPPORTED_FORMATS = {"JPEG", "PNG"}

    def __init__(self):
        """Initialize storage service with bucket instance"""
        self.bucket = get_storage_bucket()
        self.bucket_name = self.bucket.name

    def upload_avatar(self, user_id: str, image_data: bytes) -> str:
        """
        Upload avatar to Firebase Storage

        Path structure: avatars/{user_id}.{jpg|png} (overwrites old avatar)
        Auto-detects image format (JPEG or PNG)
        Returns public URL

        Args:
            user_id: UUID of the user
            image_data: Binary image data (bytes)

        Returns:
            str: Public Firebase Storage URL for the avatar

        Raises:
            ValueError: If image is invalid or unsupported format
            Exception: If upload to Firebase fails
        """
        try:
            logger.info(f"🎨 Processing avatar for user: {user_id} ({len(image_data)} bytes)")

            # Validate size
            if len(image_data) > self.MAX_AVATAR_SIZE:
                raise ValueError(
                    f"Avatar size ({len(image_data)} bytes) exceeds limit ({self.MAX_AVATAR_SIZE} bytes)"
                )

            # Detect image format
            image_format, extension = self._detect_image_format(image_data)
            logger.info(f"✅ Image format detected: {image_format} (.{extension})")

            # Delete old avatar if exists
            self._delete_old_avatar(user_id)

            # Build storage path with detected extension
            storage_path = f"{self.AVATAR_PATH_PREFIX}/{user_id}.{extension}"
            logger.info(f"📤 Uploading avatar to: {storage_path}")

            # Get blob reference
            blob = self.bucket.blob(storage_path)

            # Upload image data with appropriate content type
            content_type = f"image/{image_format.lower()}"
            blob.upload_from_file(
                io.BytesIO(image_data),
                content_type=content_type,
                timeout=30,
            )

            # Construct public URL
            # Note: Public access is controlled via bucket-level uniform access settings
            # No need to call make_public() when uniform bucket-level access is enabled
            public_url = blob.public_url

            logger.info(f"✅ Avatar uploaded successfully: {public_url}")

            return public_url

        except ValueError as e:
            logger.error(f"❌ Avatar validation error: {str(e)}")
            raise

        except Exception as e:
            logger.error(f"❌ Avatar upload failed: {str(e)}")
            raise Exception(f"Avatar storage failed: {str(e)}")

    def _detect_image_format(self, image_data: bytes) -> tuple[str, str]:
        """
        Detect image format and return format name and extension

        Args:
            image_data: Binary image data

        Returns:
            tuple: (format_name, extension) e.g., ("JPEG", "jpg") or ("PNG", "png")

        Raises:
            ValueError: If image format is unsupported
        """
        try:
            image = Image.open(io.BytesIO(image_data))
            image_format = image.format

            if image_format not in self.SUPPORTED_FORMATS:
                raise ValueError(
                    f"Unsupported image format: {image_format}. Supported: {', '.join(self.SUPPORTED_FORMATS)}"
                )

            # Map format to extension
            extension_map = {"JPEG": "jpg", "PNG": "png"}
            extension = extension_map.get(image_format, image_format.lower())

            return image_format, extension

        except Exception as e:
            if isinstance(e, ValueError):
                raise
            raise ValueError(f"Invalid image data: {str(e)}")


    def _delete_old_avatar(self, user_id: str) -> bool:
        """
        Delete old avatar if it exists (for overwrite)
        Handles both .jpg and .png extensions

        Args:
            user_id: UUID of the user

        Returns:
            bool: True if deleted, False if didn't exist
        """
        try:
            # Try both possible extensions
            for extension in ["jpg", "png"]:
                storage_path = f"{self.AVATAR_PATH_PREFIX}/{user_id}.{extension}"
                blob = self.bucket.blob(storage_path)

                if blob.exists():
                    logger.info(f"🗑️  Deleting old avatar: {storage_path}")
                    blob.delete()
                    logger.info(f"✅ Old avatar deleted")
                    return True

            logger.info(f"ℹ️  No old avatar to delete for user: {user_id}")
            return False

        except Exception as e:
            logger.error(f"⚠️  Failed to delete old avatar: {str(e)}")
            # Don't raise - continue with upload even if delete fails
            return False

    def get_avatar_url(self, user_id: str, extension: str = "jpg") -> str:
        """
        Construct avatar URL without needing to check if file exists
        Can be used by frontend to directly construct the URL

        Args:
            user_id: UUID of the user
            extension: File extension (jpg or png) - defaults to jpg

        Returns:
            str: Public Firebase Storage URL
        """
        # Public URL format for Firebase Storage
        storage_path = f"{self.AVATAR_PATH_PREFIX}/{user_id}.{extension}"
        public_url = f"https://firebasestorage.googleapis.com/v0/b/{self.bucket_name}/o/{storage_path.replace('/', '%2F')}?alt=media"
        return public_url
