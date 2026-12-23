from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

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


@app.exception_handler(RequestValidationError)
async def invalid_request(_request: Request, exc: RequestValidationError) -> JSONResponse:
    """Leave out the input: NaN and lone surrogates parse, but cannot be sent back."""
    return JSONResponse({"detail": [{k: e[k] for k in ("type", "loc", "msg")} for e in exc.errors()]}, 422)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}
