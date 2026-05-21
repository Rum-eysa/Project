import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.clap import Clap
from app.models.article import Article
from app.schemas.article import ClapResponse
from app.core.exceptions import NotFoundException
from app.services.notification_service import NotificationService


class ClapService:
    MAX_CLAPS_PER_USER = 50

    def __init__(self, db: AsyncSession):
        self.db = db

    async def clap(self, user_id: str, article_id: str, count: int = 1) -> ClapResponse:
        """US-014: Kullanici makaleye birden fazla clap verebilir; kisi basina max 50."""
        # Makale var mi?
        article = await self.db.get(Article, article_id)
        if not article:
            raise NotFoundException("Makale", article_id)

        # Mevcut clap kaydini kontrol et
        r = await self.db.execute(
            select(Clap).where(
                Clap.user_id == user_id,
                Clap.article_id == article_id,
            )
        )
        clap = r.scalar_one_or_none()

        if clap:
            previous_count = clap.count
            clap.count = min(clap.count + count, self.MAX_CLAPS_PER_USER)
            added_count = clap.count - previous_count
        else:
            initial_count = min(count, self.MAX_CLAPS_PER_USER)
            clap = Clap(
                id=str(uuid.uuid4()),
                user_id=user_id,
                article_id=article_id,
                count=initial_count,
            )
            self.db.add(clap)
            added_count = initial_count

        article.clap_count += added_count

        if added_count > 0 and article.author_id != user_id:
            await NotificationService(self.db).create(
                user_id=article.author_id,
                notif_type="clap",
                title="Yeni clap",
                message="Makaleniz yeni clap aldı.",
                related_user_id=user_id,
                related_article_id=article_id,
            )

        await self.db.flush()

        return ClapResponse(
            article_id=article_id,
            total_claps=article.clap_count,
            user_clap_count=clap.count,
            is_clapped=clap.count > 0,
        )

    async def get_user_clap(self, user_id: str, article_id: str) -> int:
        r = await self.db.execute(
            select(Clap).where(Clap.user_id == user_id, Clap.article_id == article_id)
        )
        clap = r.scalar_one_or_none()
        return clap.count if clap else 0
