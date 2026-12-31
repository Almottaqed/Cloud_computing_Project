import os
from sqlalchemy import create_engine
from dotenv import load_dotenv

load_dotenv()  # reads .env into environment variables

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL is not set. Create a .env file.")

engine = create_engine(DATABASE_URL, pool_pre_ping=True)