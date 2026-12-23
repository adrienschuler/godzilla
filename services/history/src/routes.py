from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, Path, Query
from pydantic import Field

from . import service
from .models import Discussion, MessagePage, NewMessage, PostedMessages

OBJECT_ID = "^[0-9a-f]{24}$"
# The rule of accounts.
USERNAME = "^[a-zA-Z0-9_-]{1,32}$"

router = APIRouter(prefix="/discussion")


def authenticated_user(x_authenticated_user: Annotated[str | None, Header()] = None) -> str:
    """Trust the gateway, the only pod the network policies let in."""
    if not x_authenticated_user:
        raise HTTPException(401, "Unauthorized")
    return x_authenticated_user


User = Annotated[str, Depends(authenticated_user)]
DiscussionId = Annotated[str, Path(pattern=OBJECT_ID)]


@router.get("")
async def get_discussions(user: User) -> list[Discussion]:
    return await service.list_discussions(user)


@router.put("/{discussion_id}/users/{username}", status_code=204)
async def add_user(
    discussion_id: DiscussionId, username: Annotated[str, Path(pattern=USERNAME)], user: User
) -> None:
    await service.add_user(discussion_id, user, username)


@router.get("/{discussion_id}/messages")
async def get_messages(
    discussion_id: DiscussionId,
    user: User,
    cursor: Annotated[str | None, Query(pattern=OBJECT_ID)] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
) -> MessagePage:
    return await service.list_messages(discussion_id, user, cursor, limit)


@router.post("/{discussion_id}/messages")
async def add_messages(
    discussion_id: DiscussionId,
    user: User,
    messages: Annotated[list[NewMessage], Field(min_length=1, max_length=100)],
) -> PostedMessages:
    return await service.create_messages(discussion_id, user, [m.text for m in messages])
