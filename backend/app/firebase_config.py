"""
Firebase Admin SDK Configuration
Initializes Firebase Storage and Firestore for the backend
"""

import os
import firebase_admin
from firebase_admin import credentials, storage, firestore
from app.utils.logger import logger


class FirebaseConfig:
    """
    Firebase Admin SDK singleton
    Manages Storage and Firestore connections
    """
    
    _initialized = False
    _storage_bucket = None
    _firestore_client = None
    
    @classmethod
    def initialize(cls):
        """
        Initialize Firebase Admin SDK
        Should be called once on app startup
        """
        if cls._initialized:
            logger.warning("Firebase already initialized. Skipping.")
            return
        
        try:
            # Get credentials path from environment
            creds_path = os.getenv("FIREBASE_CREDENTIALS_PATH")
            bucket_name = os.getenv("FIREBASE_STORAGE_BUCKET")
            
            if not creds_path:
                raise ValueError("FIREBASE_CREDENTIALS_PATH not set in .env")
            
            if not bucket_name:
                raise ValueError("FIREBASE_STORAGE_BUCKET not set in .env")
            
            # Check if credentials file exists
            if not os.path.exists(creds_path):
                raise FileNotFoundError(f"Firebase credentials not found at: {creds_path}")
            
            # Initialize Firebase Admin SDK
            cred = credentials.Certificate(creds_path)
            firebase_admin.initialize_app(cred, {
                'storageBucket': bucket_name
            })
            
            # Initialize Storage bucket
            cls._storage_bucket = storage.bucket()
            
            # Initialize Firestore client
            cls._firestore_client = firestore.client()
            
            cls._initialized = True
            logger.info("✅ Firebase Admin SDK initialized successfully")
            logger.info(f"📦 Storage Bucket: {bucket_name}")
            logger.info(f"🗄️  Firestore: Connected")
            
        except Exception as e:
            logger.error(f"❌ Failed to initialize Firebase: {str(e)}")
            raise
    
    @classmethod
    def get_storage_bucket(cls):
        """Get Firebase Storage bucket instance"""
        if not cls._initialized:
            raise RuntimeError("Firebase not initialized. Call initialize() first.")
        return cls._storage_bucket
    
    @classmethod
    def get_firestore_client(cls):
        """Get Firestore client instance"""
        if not cls._initialized:
            raise RuntimeError("Firebase not initialized. Call initialize() first.")
        return cls._firestore_client
    
    @classmethod
    def is_initialized(cls) -> bool:
        """Check if Firebase is initialized"""
        return cls._initialized


# Convenience getters
def get_storage_bucket():
    """Get Storage bucket (shorthand)"""
    return FirebaseConfig.get_storage_bucket()


def get_firestore():
    """Get Firestore client (shorthand)"""
    return FirebaseConfig.get_firestore_client()