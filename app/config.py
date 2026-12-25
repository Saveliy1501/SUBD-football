import os

DB_USER = os.environ.get("FOOTBALL_DB_USER", "football")
DB_PASSWORD = os.environ.get("FOOTBALL_DB_PASSWORD", "football")
DB_DSN = os.environ.get("FOOTBALL_DB_DSN", "localhost:1521/XEPDB1")

SECRET_KEY = os.environ.get("FOOTBALL_SECRET_KEY", "dev-secret-change-me")
