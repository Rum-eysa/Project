import uuid
from typing import List
from sqlalchemy import select, func, or_
from sqlalchemy.orm import selectinload
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.tag import Tag
from app.models.tag_follow import TagFollow
from app.models.article import Article, ArticleStatus
from app.core.exceptions import NotFoundException, ConflictException


class TagService:
    def __init__(self, db: AsyncSession):
        self.db = db

    async def list_tags(self, skip: int = 0, limit: int = 100) -> List[Tag]:
        r = await self.db.execute(
            select(Tag).order_by(Tag.name).offset(skip).limit(limit)
        )
        return list(r.scalars().all())

    async def get_trending_tags(self, limit: int = 10) -> List[Tag]:
        q = (
            select(Tag)
            .join(Tag.articles)
            .where(Article.status == ArticleStatus.PUBLISHED)
            .group_by(Tag.id)
            .order_by(func.count(Article.id).desc())
            .limit(limit)
        )
        r = await self.db.execute(q)
        return list(r.scalars().all())

    async def get_articles_by_tag(self, tag_name: str) -> List[Article]:
        tag_name_lower = tag_name.lower()
        tag_filter = or_(
            func.lower(Tag.slug) == tag_name_lower,
            func.lower(Tag.name) == tag_name_lower,
        )

        r = await self.db.execute(select(Tag).where(tag_filter))
        tag = r.scalar_one_or_none()
        if not tag:
            raise NotFoundException("Etiket", tag_name)

        q = (
            select(Article)
            .join(Article.tags)
            .where(Article.status == ArticleStatus.PUBLISHED)
            .where(Tag.id == tag.id)
            .options(selectinload(Article.author), selectinload(Article.tags))
        )
        r = await self.db.execute(q)
        return list(r.scalars().all())

    # ── US-010: Etiket takibi ────────────────────────────────────────────────

    async def follow_tag(self, user_id: str, tag_id: str) -> TagFollow:
        tag = await self.db.get(Tag, tag_id)
        if not tag:
            raise NotFoundException("Etiket", tag_id)

        r = await self.db.execute(
            select(TagFollow).where(
                TagFollow.user_id == user_id,
                TagFollow.tag_id == tag_id,
            )
        )
        if r.scalar_one_or_none():
            raise ConflictException("Bu etiketi zaten takip ediyorsunuz.")

        tf = TagFollow(
            id=str(uuid.uuid4()),
            user_id=user_id,
            tag_id=tag_id,
        )
        self.db.add(tf)
        await self.db.flush()
        return tf

    async def unfollow_tag(self, user_id: str, tag_id: str) -> bool:
        r = await self.db.execute(
            select(TagFollow).where(
                TagFollow.user_id == user_id,
                TagFollow.tag_id == tag_id,
            )
        )
        tf = r.scalar_one_or_none()
        if tf:
            await self.db.delete(tf)
            await self.db.flush()
            return True
        return False

    async def is_following_tag(self, user_id: str, tag_id: str) -> bool:
        r = await self.db.execute(
            select(TagFollow).where(
                TagFollow.user_id == user_id,
                TagFollow.tag_id == tag_id,
            )
        )
        return r.scalar_one_or_none() is not None

    async def get_followed_tags(self, user_id: str) -> List[Tag]:
        q = (
            select(Tag)
            .join(TagFollow, TagFollow.tag_id == Tag.id)
            .where(TagFollow.user_id == user_id)
            .order_by(Tag.name)
        )
        r = await self.db.execute(q)
        return list(r.scalars().all())
