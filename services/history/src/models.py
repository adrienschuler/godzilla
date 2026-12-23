from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, BeforeValidator, ConfigDict, Field

Id = Annotated[str, BeforeValidator(str)]


class Document(BaseModel):
    """A MongoDB document, exposed with its `_id` as `id`."""

    model_config = ConfigDict(validate_by_name=True)

    id: Id = Field(validation_alias="_id")


class LastMessage(BaseModel):
    message_id: Id
    user_id: str
    text: str
    created_at: datetime


class Discussion(Document):
    users: list[str]
    created_at: datetime
    updated_at: datetime
    last_message: LastMessage | None = None


class Message(Document):
    discussion_id: Id
    user_id: str
    text: str
    created_at: datetime


class MessagePage(BaseModel):
    messages: list[Message]
    next_cursor: str | None


class NewMessage(BaseModel):
    text: str = Field(min_length=1, max_length=4096)


class PostedMessages(BaseModel):
    inserted_count: int
    last_message_id: Id
