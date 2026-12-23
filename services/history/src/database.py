import os

from pymongo import AsyncMongoClient

client = AsyncMongoClient(os.getenv("MONGO_URI", "mongodb://localhost:27017/godzilla"), tz_aware=True)
db = client.get_default_database()
