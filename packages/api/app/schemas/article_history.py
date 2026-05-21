"""
US-008: Yazı Düzenleme & Silme - Article History schemas
"""
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field


class ArticleHistoryCreate(BaseModel):
    """Düzenleme geçmişi oluştururken gönderilen veri"""
    title: str = Field(..., max_length=200)
    subtitle: Optional[str] = Field(None, max_length=300)
    content: str = Field(..., min_length=1)
    cover_image_url: Optional[str] = Field(None, max_length=1024)
    change_summary: Optional[str] = Field(None, max_length=255)


class ArticleHistoryRead(BaseModel):
    """Düzenleme geçmişi okurken dönen veri"""
    model_config = ConfigDict(from_attributes=True)

    id: str
    article_id: str
    title: str
    subtitle: Optional[str] = None
    content: str
    cover_image_url: Optional[str] = None
    version: int
    change_summary: Optional[str] = None
    created_at: datetime


class ArticleDeleteResponse(BaseModel):
    """Makale silme yanıtı"""
    success: bool
    message: str
    article_id: str
    deleted_at: datetime
