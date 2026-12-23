#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.15"
# dependencies = ["bcrypt", "pymongo"]
# ///
"""Replace the local data with two users, adri and camillou (password: 1234), and their discussion."""

import os
from datetime import UTC, datetime, timedelta

import bcrypt
from bson import ObjectId
from pymongo import MongoClient

USERS = ["adri", "camillou"]
MESSAGES = [
    ("adri", "Tu as vu le film hier soir ?"),
    ("camillou", "Oui, Godzilla a encore rasé Tokyo."),
    ("adri", "On y retourne samedi ?"),
]


def main() -> None:
    with MongoClient(os.getenv("MONGO_URI", "mongodb://localhost:27017/godzilla")) as client:
        db = client.get_default_database()
        for collection in (db.users, db.discussions, db.messages):
            collection.delete_many({})

        password = bcrypt.hashpw(b"1234", bcrypt.gensalt()).decode()
        db.users.insert_many({"username": user, "password": password} for user in USERS)

        discussion, start = ObjectId(), datetime.now(UTC) - timedelta(hours=1)
        messages = [
            {
                "_id": ObjectId(),
                "discussion_id": discussion,
                "user_id": user,
                "text": text,
                "created_at": start + timedelta(minutes=i),
            }
            for i, (user, text) in enumerate(MESSAGES)
        ]
        db.messages.insert_many(messages)

        last = messages[-1]
        db.discussions.insert_one(
            {
                "_id": discussion,
                "users": USERS,
                "created_at": start,
                "updated_at": last["created_at"],
                "last_message": {
                    "message_id": last["_id"],
                    "user_id": last["user_id"],
                    "text": last["text"],
                    "created_at": last["created_at"],
                },
            }
        )
        print(f"Seeded discussion {discussion} between {' and '.join(USERS)}")


if __name__ == "__main__":
    main()
