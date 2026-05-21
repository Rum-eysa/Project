"""
US-008: Yazı Düzenleme & Silme - Edit history tracking
Makalenin son 10 versiyonunu takip eder
"""
from __future__ import annotations

from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base

if TYPE_CHECKING:
    from app.models.article import Article


class ArticleHistory(Base):
    """Makale düzenleme geçmişi - son 10 versiyon tutulur"""
    __tablename__ = "article_histories"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    article_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("articles.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # Düzenlenen içerik
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    subtitle: Mapped[str | None] = mapped_column(String(300), nullable=True)
    content: Mapped[str] = mapped_column(Text, nullable=False)
    cover_image_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)

    # Metadata
    version: Mapped[int] = mapped_column(Integer, nullable=False)  # 1, 2, 3, ... (maks 10)
    change_summary: Mapped[str | None] = mapped_column(String(255), nullable=True)  # "Başlık değiştirildi"
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )

    # İlişkiler
    article: Mapped["Article"] = relationship("Article", back_populates="edit_history")

    def __repr__(self) -> str:
        return f"<ArticleHistory(id={self.id}, article_id={self.article_id}, version={self.version})>"
