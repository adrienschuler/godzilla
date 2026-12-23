from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI

from .database import client, db
from .routes import router


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    await db.discussions.create_index([("users", 1), ("updated_at", -1)])
    await db.messages.create_index([("discussion_id", 1), ("_id", -1)])
    yield
    await client.close()


app = FastAPI(title="History Service", version="1.0.0", lifespan=lifespan)
app.include_router(router)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}
