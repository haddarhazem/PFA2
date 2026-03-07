import os
import sys
from pathlib import Path
from dotenv import load_dotenv

# Load .env file before any imports
backend_root = Path(__file__).parent.parent
load_dotenv(backend_root / ".env")

# Add backend root to path
sys.path.insert(0, str(backend_root))