from dotenv import load_dotenv
import os
from app.firebase_config import FirebaseConfig
from app.utils.logger import logger

# Load .env file
load_dotenv()

try:
    FirebaseConfig.initialize()
    logger.info("✅ Firebase Admin SDK initialized successfully")
except Exception as e:
    logger.error(f"❌ Failed to initialize Firebase: {e}")