from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field

from app.models.article import ArticleStatus


class ArticleCreate(BaseModel):
    title: str = Field(..., max_length=200)
    subtitle: Optional[str] = Field(None, max_length=300)
    content: str = Field(..., min_length=1)
    cover_image_url: Optional[str] = Field(None, max_length=1024)
    status: ArticleStatus = ArticleStatus.DRAFT
    tag_names: list[str] = Field(default_factory=list)


class ArticleUpdate(BaseModel):
    title: Optional[str] = Field(None, max_length=200)
    subtitle: Optional[str] = Field(None, max_length=300)
    content: Optional[str] = None
    cover_image_url: Optional[str] = Field(None, max_length=1024)
    status: Optional[ArticleStatus] = None
    tag_names: Optional[list[str]] = None


class TagRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    slug: str
    article_count: int = 0


class UserPreview(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    username: str
    display_name: Optional[str] = None
    photo_url: Optional[str] = None


class ArticleBaseRead(BaseModel):
    """US-009: Okuma süresi tahmini dahil - liste ve detay sayfalarında gösterilir"""
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    subtitle: Optional[str] = None
    content: str
    cover_image_url: Optional[str] = None
    slug: Optional[str] = None
    status: ArticleStatus
    reading_time_minutes: int = Field(..., description="Ortalama 200 kelime/dk ile hesaplanan okuma süresi (dakika)")
    view_count: int
    clap_count: int
    author: UserPreview
    tags: list[TagRead] = Field(default_factory=list)
    created_at: datetime
    updated_at: Optional[datetime] = None
    published_at: Optional[datetime] = None
    is_bookmarked: bool = False
    is_clapped: bool = False
    is_member_only: bool = False


class ArticleRead(ArticleBaseRead):
    pass


class ArticleListItem(ArticleBaseRead):
    pass


class ClapResponse(BaseModel):
    article_id: str
    total_claps: int
    user_clap_count: int = 1
    is_clapped: bool = True


class ClapCreate(BaseModel):
    count: int = Field(1, ge=1, le=50)


class FollowResponse(BaseModel):
    following_id: str
    is_following: bool
    follower_count: int = 0


class ArticleReadingTimeInfo(BaseModel):
    """US-009: Okuma süresi bilgisi - liste ve detay sayfalarında gösterilir"""
    model_config = ConfigDict(from_attributes=True)
    
    article_id: str
    title: str
    reading_time_minutes: int = Field(..., description="Okuma süresi (dakika) - 200 kelime/dk hesaplaması")
    
    @property
    def reading_time_formatted(self) -> str:
        """Okunaklı format: '5 dakika oku'"""
        return f"{self.reading_time_minutes} dakika oku"
