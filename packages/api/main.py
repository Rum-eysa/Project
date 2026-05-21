from contextlib import asynccontextmanager
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
import os
import uuid

from app.core.config import settings
from app.core.database import engine, Base
from sqlalchemy import text
from app.core.exceptions import AppException
from app.schemas.base import ResponseEnvelope, ErrorDetail
from app.api.middleware import timing_middleware
from app.api.v1 import auth, users, articles, comments, notifications, reading_list, search, tags, upload, ai
from app.core.security import hash_password

import app.models  # noqa: F401


@asynccontextmanager
async def lifespan(app: FastAPI):
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        # Self-healing migrations for US-032 (AI-Backed Moderation)
        await conn.execute(text("ALTER TABLE articles ADD COLUMN IF NOT EXISTS moderation_score DOUBLE PRECISION DEFAULT 0.0 NOT NULL;"))
        await conn.execute(text("ALTER TABLE articles ADD COLUMN IF NOT EXISTS moderation_status VARCHAR(50) DEFAULT 'approved' NOT NULL;"))
        await conn.execute(text("ALTER TABLE articles ADD COLUMN IF NOT EXISTS moderation_reason TEXT;"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin BOOLEAN DEFAULT FALSE NOT NULL;"))
        await conn.execute(text("UPDATE users SET is_admin = TRUE WHERE username = 'admin' OR email = 'admin@gmail.com' OR email LIKE 'admin%';"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS last_username_change TIMESTAMP WITH TIME ZONE;"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS twitter_url VARCHAR(255);"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS github_url VARCHAR(255);"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS linkedin_url VARCHAR(255);"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS password_reset_jti VARCHAR(36);"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verification_jti VARCHAR(36);"))
        await conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS email_notifications_enabled BOOLEAN DEFAULT TRUE NOT NULL;"))
        await conn.execute(text("""
            CREATE TABLE IF NOT EXISTS moderation_settings (
                id SERIAL PRIMARY KEY,
                ruleset TEXT NOT NULL
            );
        """))
        await conn.execute(text("""
            CREATE TABLE IF NOT EXISTS reports (
                id VARCHAR(36) PRIMARY KEY,
                article_id VARCHAR(36) REFERENCES articles(id) ON DELETE CASCADE,
                user_id VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE,
                reason TEXT NOT NULL,
                status VARCHAR(50) DEFAULT 'pending' NOT NULL,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
            );
        """))
        await conn.execute(text("""
            CREATE TABLE IF NOT EXISTS tag_follows (
                id VARCHAR(36) PRIMARY KEY,
                user_id VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE,
                tag_id VARCHAR(36) REFERENCES tags(id) ON DELETE CASCADE,
                created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                CONSTRAINT uq_tag_follow UNIQUE (user_id, tag_id)
            );
        """))

        # ── Seed: Varsayilan kullanicilar (sadece DEBUG modunda, ilk calistirmada) ──
        if settings.DEBUG:
            seed_users = [
                {
                    "id": str(uuid.uuid4()),
                    "email": "admin@blogify.com",
                    "username": "admin",
                    "display_name": "Admin",
                    "hashed_password": hash_password("Admin123!"),
                    "is_admin": True,
                    "is_verified": True,
                    "is_active": True,
                },
                {
                    "id": str(uuid.uuid4()),
                    "email": "user@blogify.com",
                    "username": "testuser",
                    "display_name": "Test Kullanici",
                    "hashed_password": hash_password("User1234!"),
                    "is_admin": False,
                    "is_verified": True,
                    "is_active": True,
                },
                {
                    "id": str(uuid.uuid4()),
                    "email": "writer@blogify.com",
                    "username": "writer",
                    "display_name": "Yazar Hesabi",
                    "hashed_password": hash_password("Writer123!"),
                    "is_admin": False,
                    "is_verified": True,
                    "is_active": True,
                },
            ]
            for u in seed_users:
                exists = await conn.execute(
                    text("SELECT id FROM users WHERE email = :email OR username = :username"),
                    {"email": u["email"], "username": u["username"]},
                )
                if not exists.scalar_one_or_none():
                    await conn.execute(
                        text("""
                            INSERT INTO users
                              (id, email, username, display_name, hashed_password,
                               is_admin, is_verified, is_active)
                            VALUES
                              (:id, :email, :username, :display_name, :hashed_password,
                               :is_admin, :is_verified, :is_active)
                        """),
                        u,
                    )

    yield
    await engine.dispose()


app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.VERSION,
    docs_url="/docs" if settings.DEBUG else None,
    redoc_url="/redoc" if settings.DEBUG else None,
    lifespan=lifespan,
)

app.add_middleware(GZipMiddleware, minimum_size=1000)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_origin_regex=(
        r"^https?://("
        r"localhost|"
        r"127\.0\.0\.1|"
        r"0\.0\.0\.0|"
        r"\[::1\]|"
        r"10\.\d{1,3}\.\d{1,3}\.\d{1,3}|"
        r"172\.(1[6-9]|2\d|3[0-1])\.\d{1,3}\.\d{1,3}|"
        r"192\.168\.\d{1,3}\.\d{1,3}"
        r")(:\d+)?$"
    ),
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.middleware("http")(timing_middleware)


@app.exception_handler(AppException)
async def app_exception_handler(request: Request, exc: AppException):
    return JSONResponse(
        status_code=exc.status_code,
        content=ResponseEnvelope(
            success=False,
            error=ErrorDetail(
                code=exc.error_code,
                message=exc.message,
                details=exc.details,
            ),
        ).model_dump(),
    )


@app.exception_handler(Exception)
async def generic_exception_handler(request: Request, exc: Exception):
    return JSONResponse(
        status_code=500,
        content=ResponseEnvelope(
            success=False,
            error=ErrorDetail(
                code="INTERNAL_SERVER_ERROR",
                message="Beklenmeyen bir hata olustu.",
            ),
        ).model_dump(),
    )


app.include_router(auth.router,     prefix=f"{settings.API_V1_STR}/auth",     tags=["auth"])
app.include_router(users.router,    prefix=f"{settings.API_V1_STR}/users",    tags=["users"])
app.include_router(articles.router, prefix=f"{settings.API_V1_STR}/articles", tags=["articles"])
app.include_router(comments.router,     prefix=f"{settings.API_V1_STR}/articles", tags=["comments"])
app.include_router(notifications.router, prefix=f"{settings.API_V1_STR}/notifications", tags=["notifications"])
app.include_router(reading_list.router,  prefix=f"{settings.API_V1_STR}/reading-list", tags=["reading-list"])
app.include_router(search.router,        prefix=f"{settings.API_V1_STR}/search", tags=["search"])
app.include_router(tags.router,           prefix=f"{settings.API_V1_STR}/tags",   tags=["tags"])
app.include_router(upload.router,         prefix=f"{settings.API_V1_STR}/upload", tags=["upload"])
app.include_router(ai.router,             prefix=f"{settings.API_V1_STR}/ai",     tags=["ai"])

os.makedirs("uploads", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")


@app.get("/health", tags=["system"])
async def health_check():
    return ResponseEnvelope(
        success=True,
        data={"status": "ok", "version": settings.VERSION},
    )
