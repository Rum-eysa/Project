from typing import List
from sqlalchemy import select, func, or_
from sqlalchemy.orm import selectinload
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.tag import Tag
from app.models.article import Article, ArticleStatus
from app.core.exceptions import NotFoundException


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
