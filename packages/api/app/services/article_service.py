import uuid
import re
from typing import Optional, List
from datetime import datetime, timezone, timedelta

from sqlalchemy import select, func, and_, desc
from sqlalchemy.orm import selectinload
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.article import Article, ArticleStatus
from app.models.article_history import ArticleHistory
from app.models.tag import Tag
from app.models.article_tag import ArticleTag
from app.models.follow import Follow
from app.models.tag_follow import TagFollow
from app.models.clap import Clap
from app.models.reading_list import ReadingList
from app.schemas.article import ArticleCreate, ArticleUpdate
from app.core.exceptions import NotFoundException, ForbiddenException
from app.services.notification_service import NotificationService
from app.utils.reading_time import calculate_reading_time


def _generate_slug(title: str, article_id: str) -> str:
    """Basliktan URL-dostu slug olusturur."""
    slug = title.lower().strip()
    slug = re.sub(r"[^\w\s-]", "", slug)
    slug = re.sub(r"[\s_-]+", "-", slug)
    slug = slug.strip("-")
    # Benzersizlik icin ID'nin ilk 8 karakterini ekle
    return f"{slug}-{article_id[:8]}"


async def _get_or_create_tags(db: AsyncSession, tag_names: List[str]) -> List[Tag]:
    """Etiketleri getirir, yoksa olusturur."""
    tags = []
    for name in tag_names:
        slug = re.sub(r"[^\w\s-]", "", name.lower())
        slug = re.sub(r"[\s_-]+", "-", slug).strip("-")

        r = await db.execute(select(Tag).where(Tag.slug == slug))
        tag = r.scalar_one_or_none()
        if not tag:
            tag = Tag(id=str(uuid.uuid4()), name=name, slug=slug)
            db.add(tag)
            await db.flush()
        tags.append(tag)
    return tags


class ArticleService:

    def __init__(self, db: AsyncSession):
        self.db = db

    # ── US-006 + US-007: Olustur (Taslak veya Yayinla) ──────────────────────

    async def create(self, author_id: str, schema: ArticleCreate) -> Article:
        article_id = str(uuid.uuid4())
        now = datetime.now(timezone.utc)

        article = Article(
            id=article_id,
            author_id=author_id,
            title=schema.title,
            subtitle=schema.subtitle,
            content=schema.content,
            cover_image_url=schema.cover_image_url,
            status=schema.status,
            reading_time_minutes=calculate_reading_time(schema.content),
            slug=_generate_slug(schema.title, article_id) if schema.status == ArticleStatus.PUBLISHED else None,
            published_at=now if schema.status == ArticleStatus.PUBLISHED else None,
        )
        self.db.add(article)
        await self.db.flush()

        # Etiketleri isle
        if schema.tag_names:
            tags = await _get_or_create_tags(self.db, schema.tag_names)
            for tag in tags:
                self.db.add(ArticleTag(article_id=article.id, tag_id=tag.id))
            await self.db.flush()

        # Iliskileri yukle
        ret_article = await self._get_with_relations(article.id)
        if schema.status == ArticleStatus.PUBLISHED:
            try:
                from app.services.moderation_service import ModerationService
                mod_svc = ModerationService(self.db)
                await mod_svc.moderate_article(article.id)
                ret_article = await self._get_with_relations(article.id)
            except Exception as e:
                import logging
                logging.getLogger("app.articles").error(f"Error in auto-moderation during create: {e}")
            await self._notify_followers_about_new_article(ret_article)
        return ret_article

    # ── US-008: Guncelle ─────────────────────────────────────────────────────

    async def _save_edit_history(
        self, article: Article, change_summary: Optional[str] = None
    ) -> None:
        """Makale güncellenmeden önce mevcut durumu geçmişe kaydeder (max 10 versiyon)"""
        # Mevcut versiyon sayısını al
        r = await self.db.execute(
            select(func.count(ArticleHistory.id)).where(
                ArticleHistory.article_id == article.id
            )
        )
        version_count = r.scalar() or 0

        # Eğer 10 versiyondan fazlaysa, en eski olanı sil
        if version_count >= 10:
            oldest = await self.db.execute(
                select(ArticleHistory)
                .where(ArticleHistory.article_id == article.id)
                .order_by(ArticleHistory.created_at.asc())
                .limit(1)
            )
            oldest_history = oldest.scalar_one_or_none()
            if oldest_history:
                await self.db.delete(oldest_history)
                await self.db.flush()
                version_count -= 1

        # Yeni versiyonu kaydet
        history = ArticleHistory(
            id=str(uuid.uuid4()),
            article_id=article.id,
            title=article.title,
            subtitle=article.subtitle,
            content=article.content,
            cover_image_url=article.cover_image_url,
            version=version_count + 1,
            change_summary=change_summary,
        )
        self.db.add(history)
        await self.db.flush()

    async def update(self, article_id: str, author_id: str, schema: ArticleUpdate, change_summary: Optional[str] = None) -> Article:
        article = await self._get_with_relations(article_id)
        if not article:
            raise NotFoundException("Makale", article_id)
        if article.author_id != author_id:
            raise ForbiddenException("Bu makaleyi duzenleme yetkiniz yok.")
        if article.is_deleted:
            raise ForbiddenException("Silinen makale düzenlenemez.")
        was_published = article.status == ArticleStatus.PUBLISHED

        # Güncellenmeden önce geçmişe kaydet
        has_changes = any([
            schema.title is not None,
            schema.subtitle is not None,
            schema.content is not None,
            schema.cover_image_url is not None,
        ])
        if has_changes:
            await self._save_edit_history(article, change_summary)

        if schema.title is not None:
            article.title = schema.title
        if schema.subtitle is not None:
            article.subtitle = schema.subtitle
        if schema.content is not None:
            article.content = schema.content
            article.reading_time_minutes = calculate_reading_time(schema.content)
        if schema.cover_image_url is not None:
            article.cover_image_url = schema.cover_image_url

        # Yayinlama durumu degistiyse
        if schema.status is not None and schema.status != article.status:
            article.status = schema.status
            if schema.status == ArticleStatus.PUBLISHED and not article.published_at:
                article.published_at = datetime.now(timezone.utc)
                article.slug = _generate_slug(article.title, article.id)

        # Etiketleri guncelle
        if schema.tag_names is not None:
            await self.db.execute(
                ArticleTag.__table__.delete().where(ArticleTag.article_id == article_id)
            )
            await self.db.flush()
            if schema.tag_names:
                tags = await _get_or_create_tags(self.db, schema.tag_names)
                for tag in tags:
                    self.db.add(ArticleTag(article_id=article.id, tag_id=tag.id))
                await self.db.flush()

        ret_article = await self._get_with_relations(article_id)
        if ret_article.status == ArticleStatus.PUBLISHED:
            try:
                from app.services.moderation_service import ModerationService
                mod_svc = ModerationService(self.db)
                await mod_svc.moderate_article(article_id)
                ret_article = await self._get_with_relations(article_id)
            except Exception as e:
                import logging
                logging.getLogger("app.articles").error(f"Error in auto-moderation during update: {e}")
            if not was_published:
                await self._notify_followers_about_new_article(ret_article)
        return ret_article

    # ── US-008: Sil ──────────────────────────────────────────────────────────

    async def delete(self, article_id: str, author_id: str) -> None:
        """Soft delete - makale işaretlenir ama kalıcı olarak silinmez"""
        article = await self._get_by_id(article_id)
        if not article:
            raise NotFoundException("Makale", article_id)
        if article.author_id != author_id:
            raise ForbiddenException("Bu makaleyi silme yetkiniz yok.")
        
        # Soft delete
        article.is_deleted = True
        article.deleted_at = datetime.now(timezone.utc)
        await self.db.flush()

    async def permanently_delete(self, article_id: str, author_id: str) -> None:
        """Kalıcı silme - makale ve tüm geçmişi tamamen silinir"""
        article = await self._get_by_id(article_id)
        if not article:
            raise NotFoundException("Makale", article_id)
        if article.author_id != author_id:
            raise ForbiddenException("Bu makaleyi silme yetkiniz yok.")
        
        # Hard delete - cascade ilişkiler otomatik silinir
        await self.db.delete(article)
        await self.db.flush()

    async def restore_deleted(self, article_id: str, author_id: str) -> Article:
        """Soft-deleted makaleyi geri yükle"""
        article = await self._get_with_relations(article_id)
        if not article:
            raise NotFoundException("Makale", article_id)
        if article.author_id != author_id:
            raise ForbiddenException("Bu makaleyi geri yüklemek için yetkiniz yok.")
        if not article.is_deleted:
            raise ForbiddenException("Bu makale silinmemiş.")
        
        article.is_deleted = False
        article.deleted_at = None
        await self.db.flush()
        return await self._get_with_relations(article_id)

    async def get_edit_history(self, article_id: str, limit: int = 10) -> List[ArticleHistory]:
        """Makale için düzenleme geçmişini döndürür"""
        r = await self.db.execute(
            select(ArticleHistory)
            .where(ArticleHistory.article_id == article_id)
            .order_by(desc(ArticleHistory.version))
            .limit(limit)
        )
        return list(r.scalars().all())

    async def restore_version(self, article_id: str, author_id: str, version: int) -> Article:
        """Makaleyi belirli bir versiyona geri yükle"""
        article = await self._get_by_id(article_id)
        if not article:
            raise NotFoundException("Makale", article_id)
        if article.author_id != author_id:
            raise ForbiddenException("Bu makaleyi geri yüklemek için yetkiniz yok.")
        
        # Geçmiş versiyonu bul
        r = await self.db.execute(
            select(ArticleHistory)
            .where(
                ArticleHistory.article_id == article_id,
                ArticleHistory.version == version,
            )
        )
        history = r.scalar_one_or_none()
        if not history:
            raise NotFoundException(f"Versiyon {version}", article_id)
        
        # Mevcut durumu kaydet
        await self._save_edit_history(article, f"Versiyon {version}e geri yüklendi")
        
        # Eski versiyondan geri yükle
        article.title = history.title
        article.subtitle = history.subtitle
        article.content = history.content
        article.cover_image_url = history.cover_image_url
        article.reading_time_minutes = calculate_reading_time(history.content)
        await self.db.flush()
        
        return await self._get_with_relations(article_id)

    # ── Okuma ────────────────────────────────────────────────────────────────

    async def get_by_id(self, article_id: str) -> Optional[Article]:
        ret_article = await self._get_with_relations(article_id)
        if ret_article.status == ArticleStatus.PUBLISHED:
            try:
                from app.services.moderation_service import ModerationService
                mod_svc = ModerationService(self.db)
                await mod_svc.moderate_article(article_id)
                ret_article = await self._get_with_relations(article_id)
            except Exception as e:
                import logging
                logging.getLogger("app.articles").error(f"Error in auto-moderation during update: {e}")
        return ret_article

    async def get_by_slug(self, slug: str) -> Optional[Article]:
        r = await self.db.execute(
            select(Article)
            .where(Article.slug == slug)
            .options(
                selectinload(Article.author),
                selectinload(Article.tags),
            )
        )
        return r.scalar_one_or_none()

    async def get_published(self, skip: int = 0, limit: int = 20) -> List[Article]:
        r = await self.db.execute(
            select(Article)
            .where(Article.status == ArticleStatus.PUBLISHED)
            .order_by(Article.published_at.desc())
            .offset(skip)
            .limit(limit)
            .options(
                selectinload(Article.author),
                selectinload(Article.tags),
            )
        )
        return list(r.scalars().all())

    async def get_by_author(
        self, author_id: str, include_drafts: bool = False, skip: int = 0, limit: int = 20
    ) -> List[Article]:
        q = select(Article).where(Article.author_id == author_id)
        if not include_drafts:
            q = q.where(Article.status == ArticleStatus.PUBLISHED)
        q = q.order_by(Article.created_at.desc()).offset(skip).limit(limit)
        q = q.options(selectinload(Article.author), selectinload(Article.tags))
        r = await self.db.execute(q)
        return list(r.scalars().all())

    async def increment_view(self, article_id: str) -> None:
        article = await self._get_by_id(article_id)
        if article:
            article.view_count += 1
            await self.db.flush()

    # ── US-010: Kişiselleştirilmiş Feed ──────────────────────────────────────

    async def get_personalized_feed(
        self, user_id: str, skip: int = 0, limit: int = 20, days_back: int = 30
    ) -> list[Article]:
        """
        US-010: Takip edilen yazarların ve etiketlerin son yazılarını getirir.
        
        Öncelik sırası:
        1. Takip edilen yazarların yazıları (en yüksek öncelik)
        2. Takip edilen etiketlerdeki yazılar
        3. Engagement skoru (beğeni + okuma)
        4. Yayınlama tarihi (en yeni)
        
        Args:
            user_id: Kullanıcı ID'si
            skip: Kaç yazı atlanacak (sayfalama)
            limit: Kaç yazı döndürülecek
            days_back: Kaç günün içindeki yazıları göster
        
        Returns:
            Sıralanmış makale listesi (infinite scroll uyumlu)
        """
        from sqlalchemy import or_, desc, case
        from datetime import timedelta

        # Takip edilen yazar ID'leri
        follow_sub = select(Follow.following_id).where(Follow.follower_id == user_id)
        
        # Takip edilen etiket ID'leri
        tag_follow_sub = select(TagFollow.tag_id).where(TagFollow.user_id == user_id)
        
        # Takip edilen etiketlere sahip makale ID'leri
        article_tag_sub = select(ArticleTag.article_id).where(
            ArticleTag.tag_id.in_(tag_follow_sub)
        )

        # Engagement skoru (beğeni ağırı %60, okuma %40)
        engagement_score = (
            Article.clap_count * 0.6 +
            Article.view_count * 0.4
        ).label("engagement_score")

        # Yayınlama tarihi önceliği
        time_window = datetime.now(timezone.utc) - timedelta(days=days_back)

        # Ana sorgu
        q = (
            select(Article, engagement_score)
            .where(Article.status == ArticleStatus.PUBLISHED)
            .where(Article.is_deleted == False)  # Silinmiş yazıları hariç tut
            .where(Article.moderation_status == "approved")  # Onaylanmış yazılar
            .where(Article.published_at >= time_window)  # Son 30 günün yazıları
            .where(
                or_(
                    Article.author_id.in_(follow_sub),  # Takip edilen yazarlar
                    Article.id.in_(article_tag_sub),     # Takip edilen etiketler
                )
            )
            .order_by(
                # 1. Takip edilen yazarlar (%70 öncelik)
                case(
                    (Article.author_id.in_(follow_sub), 1),
                    else_=0,
                ).desc(),
                # 2. Engagement skoru (beğeni + okuma)
                desc(engagement_score),
                # 3. Yayınlama tarihi (en yeni)
                Article.published_at.desc(),
            )
            .offset(skip)
            .limit(limit)
            .options(
                selectinload(Article.author),
                selectinload(Article.tags),
            )
        )

        r = await self.db.execute(q)
        rows = r.all()
        return [row[0] for row in rows]

    async def get_personalized_feed_no_follows(
        self, user_id: str, skip: int = 0, limit: int = 20, days_back: int = 30
    ) -> list[Article]:
        """
        US-010 Fallback: Kullanıcı hiçkimseyi takip etmiyorsa, 
        popüler ve son yazıları göster.
        """
        from datetime import timedelta

        time_window = datetime.now(timezone.utc) - timedelta(days=days_back)
        
        engagement_score = (
            Article.clap_count * 0.6 +
            Article.view_count * 0.4
        ).label("engagement_score")

        q = (
            select(Article, engagement_score)
            .where(Article.status == ArticleStatus.PUBLISHED)
            .where(Article.is_deleted == False)
            .where(Article.moderation_status == "approved")
            .where(Article.published_at >= time_window)
            .order_by(
                desc(engagement_score),
                Article.published_at.desc(),
            )
            .offset(skip)
            .limit(limit)
            .options(
                selectinload(Article.author),
                selectinload(Article.tags),
            )
        )

        r = await self.db.execute(q)
        rows = r.all()
        return [row[0] for row in rows]

    async def get_user_article_flags(
        self, user_id: str, article_ids: list[str]
    ) -> dict[str, dict[str, bool]]:
        """Kullanıcının makaleler için clap/bookmark durumlarını döndürür."""
        if not article_ids:
            return {}

        clap_r = await self.db.execute(
            select(Clap.article_id).where(
                Clap.user_id == user_id,
                Clap.article_id.in_(article_ids),
            )
        )
        clapped_ids = {row for row in clap_r.scalars().all()}

        bookmark_r = await self.db.execute(
            select(ReadingList.article_id).where(
                ReadingList.user_id == user_id,
                ReadingList.article_id.in_(article_ids),
            )
        )
        bookmarked_ids = {row for row in bookmark_r.scalars().all()}

        return {
            aid: {
                "is_clapped": aid in clapped_ids,
                "is_bookmarked": aid in bookmarked_ids,
            }
            for aid in article_ids
        }

    # ── Yardimcilar ──────────────────────────────────────────────────────────

    async def _get_by_id(self, article_id: str) -> Optional[Article]:
        r = await self.db.execute(select(Article).where(Article.id == article_id))
        return r.scalar_one_or_none()

    async def _get_with_relations(self, article_id: str) -> Optional[Article]:
        r = await self.db.execute(
            select(Article)
            .where(Article.id == article_id)
            .options(
                selectinload(Article.author),
                selectinload(Article.tags),
            )
        )
        return r.scalar_one_or_none()

    async def _notify_followers_about_new_article(self, article: Article) -> None:
        follower_r = await self.db.execute(
            select(Follow.follower_id).where(Follow.following_id == article.author_id)
        )
        notification_svc = NotificationService(self.db)
        for follower_id in follower_r.scalars().all():
            await notification_svc.create(
                user_id=follower_id,
                notif_type="new_article",
                title="Yeni makale",
                message=f"Takip ettiğiniz yazar yeni bir makale yayınladı: {article.title}",
                related_user_id=article.author_id,
                related_article_id=article.id,
            )
