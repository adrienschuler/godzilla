from datetime import UTC, datetime

from bson import ObjectId
from fastapi import HTTPException
from pymongo.errors import DuplicateKeyError

from .database import db
from .models import Discussion, Message, MessagePage, PostedMessages


def not_found() -> HTTPException:
    """Answer the same for a missing discussion and for someone else's."""
    return HTTPException(404, "Discussion not found")


async def list_discussions(user: str) -> list[Discussion]:
    cursor = db.discussions.find({"users": user}).sort("updated_at", -1)
    return [Discussion.model_validate(doc) async for doc in cursor]


async def list_messages(discussion_id: str, user: str, cursor: str | None, limit: int) -> MessagePage:
    discussion = ObjectId(discussion_id)
    if not await db.discussions.find_one({"_id": discussion, "users": user}):
        raise not_found()

    query: dict[str, object] = {"discussion_id": discussion}
    if cursor:
        query["_id"] = {"$lt": ObjectId(cursor)}
    found = db.messages.find(query).sort("_id", -1).limit(limit)
    messages = [Message.model_validate(doc) async for doc in found]
    return MessagePage(messages=messages, next_cursor=messages[-1].id if len(messages) == limit else None)


async def update_discussion(
    discussion: ObjectId, user: str, now: datetime, *, users: list[str], fields: dict[str, object]
) -> None:
    """Update a discussion the user belongs to, or start it."""
    try:
        # Someone else's discussion does not match, so the upsert collides with its _id.
        # $elemMatch, unlike an equality, is not copied into the upserted document.
        await db.discussions.update_one(
            {"_id": discussion, "users": {"$elemMatch": {"$eq": user}}},
            {
                "$set": {"updated_at": now, **fields},
                "$addToSet": {"users": {"$each": users}},
                "$setOnInsert": {"created_at": now},
            },
            upsert=True,
        )
    except DuplicateKeyError:
        raise not_found() from None


async def add_user(discussion_id: str, user: str, invited: str) -> None:
    await update_discussion(
        ObjectId(discussion_id), user, datetime.now(UTC), users=[user, invited], fields={}
    )


async def create_messages(discussion_id: str, user: str, texts: list[str]) -> PostedMessages:
    discussion = ObjectId(discussion_id)
    now = datetime.now(UTC)
    docs = [
        {"_id": ObjectId(), "discussion_id": discussion, "user_id": user, "text": text, "created_at": now}
        for text in texts
    ]
    last = docs[-1]
    last_message = {"message_id": last["_id"], "user_id": user, "text": last["text"], "created_at": now}

    await update_discussion(discussion, user, now, users=[user], fields={"last_message": last_message})
    await db.messages.insert_many(docs)
    return PostedMessages(inserted_count=len(docs), last_message_id=last["_id"])
