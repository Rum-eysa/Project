from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from app.models.article import ArticleStatus


class ArticleCreate(BaseModel):
    title: str = Field(..., max_length=200)
    subtitle: Optional[str] = Field(None, max_length=300)
    content: str
    cover_image_url: Optional[str] = Field(None, max_length=1024)
    status: ArticleStatus = ArticleStatus.DRAFT
    slug: Optional[str] = Field(None, max_length=250)
    reading_time_minutes: int = Field(1, ge=1)
    tag_ids: list[str] = []          # tag UUID listesi


class ArticleUpdate(BaseModel):
    title: Optional[str] = Field(None, max_length=200)
    subtitle: Optional[str] = Field(None, max_length=300)
    content: Optional[str] = None
    cover_image_url: Optional[str] = None
    status: Optional[ArticleStatus] = None
    slug: Optional[str] = Field(None, max_length=250)
    reading_time_minutes: Optional[int] = Field(None, ge=1)
    tag_ids: Optional[list[str]] = None


class TagOut(BaseModel):
    id: str
    name: str

    model_config = {"from_attributes": True}


class ArticleOut(BaseModel):
    id: str
    author_id: str
    title: str
    subtitle: Optional[str]
    content: str
    cover_image_url: Optional[str]
    status: ArticleStatus
    slug: Optional[str]
    reading_time_minutes: int
    view_count: int
    clap_count: int
    created_at: datetime
    updated_at: Optional[datetime]
    published_at: Optional[datetime]
    tags: list[TagOut] = []

    model_config = {"from_attributes": True}