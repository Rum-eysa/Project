from __future__ import annotations

import enum
from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import DateTime, Enum, Float, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base

if TYPE_CHECKING:
    from app.models.user import User
    from app.models.tag import Tag
    from app.models.clap import Clap
    from app.models.comment import Comment
    from app.models.article_history import ArticleHistory


class ArticleStatus(str, enum.Enum):
    DRAFT     = "draft"
    PUBLISHED = "published"
    ARCHIVED  = "archived"


class Article(Base):
    __tablename__ = "articles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    author_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # Icerik
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    subtitle: Mapped[str | None] = mapped_column(String(300), nullable=True)
    content: Mapped[str] = mapped_column(Text, nullable=False)          # Rich text (HTML/Markdown)
    cover_image_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)

    # Yayinlama
    status: Mapped[ArticleStatus] = mapped_column(
        Enum(ArticleStatus), default=ArticleStatus.DRAFT, nullable=False, index=True
    )
    slug: Mapped[str | None] = mapped_column(String(250), unique=True, nullable=True, index=True)
    reading_time_minutes: Mapped[int] = mapped_column(Integer, default=1)

    # Istatistik
    view_count: Mapped[int] = mapped_column(Integer, default=0)
    clap_count: Mapped[int] = mapped_column(Integer, default=0)

    # Moderasyon (US-032: AI Destekli Icerik Moderasyonu)
    moderation_score: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    moderation_status: Mapped[str] = mapped_column(String(50), default="approved", nullable=False)
    moderation_reason: Mapped[str | None] = mapped_column(Text, nullable=True)

    # Zaman
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    updated_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), onupdate=func.now(), nullable=True
    )
    published_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

    # US-008: Silme (soft delete)
    is_deleted: Mapped[bool] = mapped_column(default=False, nullable=False, index=True)
    deleted_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

    # Iliskiler
    author: Mapped["User"] = relationship("User", back_populates="articles")
    tags: Mapped[list["Tag"]] = relationship(
        secondary="article_tags", back_populates="articles"
    )
    claps: Mapped[list["Clap"]] = relationship(
        back_populates="article", cascade="all, delete-orphan"
    )
    comments: Mapped[list["Comment"]] = relationship(
        back_populates="article", cascade="all, delete-orphan"
    )
    edit_history: Mapped[list["ArticleHistory"]] = relationship(
        back_populates="article", cascade="all, delete-orphan"
    )
