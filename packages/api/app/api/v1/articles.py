from fastapi import APIRouter, Query
from datetime import datetime, timezone, timedelta
from sqlalchemy.orm import selectinload
from sqlalchemy import desc, select

from app.api.dependencies import CurrentUser, DBSession
from app.schemas.base import ResponseEnvelope, ok
from app.schemas.article import (
    ArticleCreate, ArticleRead, ArticleUpdate,
    ArticleListItem, ClapCreate, ClapResponse, FollowResponse,
)
from app.schemas.article_history import ArticleHistoryRead
from app.services.article_service import ArticleService
from app.services.clap_service import ClapService
from app.services.follow_service import FollowService
from app.models.article import Article, ArticleStatus
from app.core.exceptions import NotFoundException

router = APIRouter()


# ── US-006 + US-007: Olustur ──────────────────────────────────────────────────

@router.post(
    "",
    response_model=ResponseEnvelope[ArticleRead],
    status_code=201,
    summary="US-006/007 — Taslak kaydet veya yayinla",
)
async def create_article(
    body: ArticleCreate,
    current_user: CurrentUser,
    db: DBSession,
):
    """
    status='draft'  → taslak kaydeder (US-006)
    status='published' → yayinlar (US-007)
    """
    svc = ArticleService(db)
    article = await svc.create(author_id=current_user.id, schema=body)
    return ok(ArticleRead.model_validate(article))


# ── Listeleme ─────────────────────────────────────────────────────────────────

@router.get(
    "",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="Yayinlanmis makaleler",
)
async def list_articles(
    db: DBSession,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
):
    svc = ArticleService(db)
    articles = await svc.get_published(skip=skip, limit=limit)
    return ok(
        [ArticleListItem.model_validate(a) for a in articles],
        meta={"skip": skip, "limit": limit},
    )


@router.get(
    "/feed",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="US-010 — Kişiselleştirilmiş feed",
)
async def personalized_feed(
    current_user: CurrentUser,
    db: DBSession,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    days_back: int = Query(30, ge=1, le=365),
):
    """
    US-010: Giriş yapmış kullanıcı için kişiselleştirilmiş feed.
    
    Özellikler:
    • Takip edilen yazarların son yazıları (yüksek öncelik)
    • Takip edilen etiketlerdeki yazılar
    • Beğeni/okuma geçmişine göre sıralama
    • Sonsuz kaydırma (infinite scroll) desteği
    
    Query Parameters:
    - skip: Kaç yazı atlanacak (sayfalama) - default: 0
    - limit: Kaç yazı döndürülecek - default: 20
    - days_back: Kaç günün içindeki yazılar - default: 30
    
    Response:
    ```json
    {
      "success": true,
      "data": [
        {
          "id": "123",
          "title": "Makale",
          "reading_time_minutes": 5,
          ...
        }
      ],
      "meta": {
        "skip": 0,
        "limit": 20,
        "total_available": true
      }
    }
    ```
    """
    svc = ArticleService(db)
    
    # Personalized feed al (takip edilen yazarlar + etiketler)
    articles = await svc.get_personalized_feed(
        user_id=current_user.id, skip=skip, limit=limit, days_back=days_back
    )
    
    # Eğer takip edilen kimse yoksa, popüler yazıları göster
    if not articles:
        articles = await svc.get_personalized_feed_no_follows(
            user_id=current_user.id, skip=skip, limit=limit, days_back=days_back
        )
    
    article_ids = [a.id for a in articles]
    flags = await svc.get_user_article_flags(current_user.id, article_ids)

    result = []
    for a in articles:
        item = ArticleListItem.model_validate(a)
        flag = flags.get(a.id, {})
        item.is_clapped = flag.get("is_clapped", False)
        item.is_bookmarked = flag.get("is_bookmarked", False)
        result.append(item)

    return ok(
        result,
        meta={
            "skip": skip,
            "limit": limit,
            "days_back": days_back,
            "total_available": len(result) == limit,  # Daha fazla yazı var mı?
        }
    )


@router.get(
    "/feed/trending",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="US-010 — Trend yazılar (takip etmediğim de dahil)",
)
async def trending_articles(
    current_user: CurrentUser,
    db: DBSession,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    days_back: int = Query(7, ge=1, le=90),
):
    """
    US-010 Ek: Platform'daki en popüler yazılar.
    
    Sıralama kriteri:
    1. Beğeni sayısı (%60 ağırlık)
    2. Görüntüleme sayısı (%40 ağırlık)
    3. Yayınlama tarihi (en yeni)
    
    Kullanım: Keşfet/Explore sayfası
    """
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

    svc = ArticleService(db)
    r = await db.execute(q)
    rows = r.all()
    articles = [row[0] for row in rows]

    article_ids = [a.id for a in articles]
    flags = await svc.get_user_article_flags(current_user.id, article_ids)

    result = []
    for a in articles:
        item = ArticleListItem.model_validate(a)
        flag = flags.get(a.id, {})
        item.is_clapped = flag.get("is_clapped", False)
        item.is_bookmarked = flag.get("is_bookmarked", False)
        result.append(item)

    return ok(
        result,
        meta={
            "skip": skip,
            "limit": limit,
            "type": "trending",
            "days_back": days_back,
        }
    )


@router.get(
    "/my",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="Benim makalelerim (taslaklar dahil)",
)
async def my_articles(
    current_user: CurrentUser,
    db: DBSession,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
):
    svc = ArticleService(db)
    articles = await svc.get_by_author(
        author_id=current_user.id, include_drafts=True, skip=skip, limit=limit
    )
    return ok([ArticleListItem.model_validate(a) for a in articles])


# ── Tekil okuma ───────────────────────────────────────────────────────────────

@router.get(
    "/{article_id}",
    response_model=ResponseEnvelope[ArticleRead],
    summary="Makale detayi",
)
async def get_article(article_id: str, db: DBSession):
    svc = ArticleService(db)
    article = await svc.get_by_id(article_id)
    if not article:
        raise NotFoundException("Makale", article_id)
    await svc.increment_view(article_id)
    return ok(ArticleRead.model_validate(article))


# ── US-008: Guncelle ─────────────────────────────────────────────────────────

@router.patch(
    "/{article_id}",
    response_model=ResponseEnvelope[ArticleRead],
    summary="US-008 — Makale duzenle",
)
async def update_article(
    article_id: str,
    body: ArticleUpdate,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = ArticleService(db)
    article = await svc.update(
        article_id=article_id, author_id=current_user.id, schema=body
    )
    return ok(ArticleRead.model_validate(article))


# ── US-008: Sil ───────────────────────────────────────────────────────────────

@router.delete(
    "/{article_id}",
    response_model=ResponseEnvelope[dict],
    summary="US-008 — Makale sil",
)
async def delete_article(
    article_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = ArticleService(db)
    await svc.delete(article_id=article_id, author_id=current_user.id)
    return ok({"message": "Makale silindi."})


# ── US-008: Düzenleme Geçmişi ─────────────────────────────────────────────────

@router.get(
    "/{article_id}/history",
    response_model=ResponseEnvelope[list[ArticleHistoryRead]],
    summary="US-008 — Makale düzenleme geçmişi (son 10 versiyon)",
)
async def get_article_history(
    article_id: str,
    db: DBSession,
    limit: int = Query(10, ge=1, le=10),
):
    """
    Makale için düzenleme geçmişini döndürür.
    - version: 1 en eski, 10 en yenisi
    - change_summary: Ne değiştiği açıklaması
    - created_at: Değişiklik tarihi
    """
    svc = ArticleService(db)
    article = await svc.get_by_id(article_id)
    if not article:
        raise NotFoundException("Makale", article_id)
    
    history = await svc.get_edit_history(article_id, limit=limit)
    return ok([ArticleHistoryRead.model_validate(h) for h in history])


@router.put(
    "/{article_id}/history/{version}",
    response_model=ResponseEnvelope[ArticleRead],
    summary="US-008 — Makaleyi belirli versiyona geri yükle",
)
async def restore_article_version(
    article_id: str,
    version: int,
    current_user: CurrentUser,
    db: DBSession,
):
    """
    Makaleyi belirli bir versiyona geri yükle.
    - Mevcut durum geçmişe kaydedilir
    - İstenen versiyon geri yüklenir
    - updated_at otomatik olarak güncellenir
    """
    svc = ArticleService(db)
    article = await svc.restore_version(article_id, current_user.id, version)
    return ok(ArticleRead.model_validate(article))


@router.post(
    "/{article_id}/restore",
    response_model=ResponseEnvelope[ArticleRead],
    summary="US-008 — Soft-deleted makaleyi geri yükle",
)
async def restore_deleted_article(
    article_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    """
    Soft-deleted (silinmiş ama kalıcı değil) makaleyi geri yükle.
    """
    svc = ArticleService(db)
    article = await svc.restore_deleted(article_id, current_user.id)
    return ok(ArticleRead.model_validate(article))


# ── US-009: Okuma Süresi Tahmini ──────────────────────────────────────────────

@router.get(
    "/{article_id}/reading-time",
    response_model=ResponseEnvelope[dict],
    summary="US-009 — Okuma süresi tahmini",
)
async def get_article_reading_time(
    article_id: str,
    db: DBSession,
):
    """
    Makale için okuma süresi bilgisini döndür.
    
    Özellikler:
    • Ortalama 200 kelime/dakika hesaplaması
    • İnsan tarafından okunabilir format: "5 dakika oku"
    • Kelime sayısı da döndürülür
    
    Response:
    ```json
    {
      "success": true,
      "data": {
        "article_id": "abc-123",
        "reading_time_minutes": 5,
        "reading_time_formatted": "5 dakika oku",
        "word_count": 1000,
        "title": "Makale başlığı"
      }
    }
    ```
    """
    svc = ArticleService(db)
    article = await svc.get_by_id(article_id)
    if not article:
        raise NotFoundException("Makale", article_id)
    
    from app.utils.reading_time import get_word_count, format_reading_time
    
    word_count = get_word_count(article.content)
    reading_time_formatted = format_reading_time(article.reading_time_minutes)
    
    return ok({
        "article_id": article.id,
        "title": article.title,
        "reading_time_minutes": article.reading_time_minutes,
        "reading_time_formatted": reading_time_formatted,
        "word_count": word_count,
    })


# ── US-014: Clap ─────────────────────────────────────────────────────────────

@router.post(
    "/{article_id}/clap",
    response_model=ResponseEnvelope[ClapResponse],
    summary="US-014 — Makaleyi begeni (Clap)",
)
async def clap_article(
    article_id: str,
    current_user: CurrentUser,
    db: DBSession,
    body: ClapCreate | None = None,
    count: int = Query(1, ge=1, le=50),
):
    svc = ClapService(db)
    clap_count = body.count if body else count
    result = await svc.clap(
        user_id=current_user.id,
        article_id=article_id,
        count=clap_count,
    )
    return ok(result)


# ── US-016: Takip ─────────────────────────────────────────────────────────────

@router.post(
    "/authors/{author_id}/follow",
    response_model=ResponseEnvelope[FollowResponse],
    summary="US-016 — Yazar takip et",
)
async def follow_author(
    author_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = FollowService(db)
    result = await svc.follow(
        follower_id=current_user.id, following_id=author_id
    )
    return ok(result)


@router.delete(
    "/authors/{author_id}/follow",
    response_model=ResponseEnvelope[FollowResponse],
    summary="US-016 — Takibi birak",
)
async def unfollow_author(
    author_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = FollowService(db)
    result = await svc.unfollow(
        follower_id=current_user.id, following_id=author_id
    )
    return ok(result)


# ── US-025: İçerik Raporlama (Content Reporting) ─────────────────────────────

from app.schemas.ai import ReportRequest
from app.models.report import Report
import uuid

@router.post(
    "/{article_id}/report",
    response_model=ResponseEnvelope[dict],
    summary="US-025 — İçeriği rapor et",
)
async def report_article(
    article_id: str,
    body: ReportRequest,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = ArticleService(db)
    article = await svc.get_by_id(article_id)
    if not article:
        raise NotFoundException("Makale", article_id)

    report = Report(
        id=str(uuid.uuid4()),
        article_id=article_id,
        user_id=current_user.id,
        reason=body.reason,
        status="pending"
    )
    db.add(report)
    await db.commit()
    return ok({"message": "İçerik başarıyla rapor edildi. Teşekkür ederiz."})
