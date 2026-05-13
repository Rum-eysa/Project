import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.api.dependencies import get_current_user   # JWT'den gelen user
from app.models.article import Article, ArticleStatus
from app.models.tag import Tag
from app.schemas.article import ArticleCreate, ArticleUpdate, ArticleOut

router = APIRouter(prefix="/articles", tags=["Articles"])


# ── Yardımcı ─────────────────────────────────────────────────────────────────

def _get_or_404(article_id: str, db: Session) -> Article:
    article = db.query(Article).filter(Article.id == article_id).first()
    if not article:
        raise HTTPException(status_code=404, detail="Makale bulunamadı")
    return article


def _resolve_tags(tag_ids: list[str], db: Session) -> list[Tag]:
    if not tag_ids:
        return []
    tags = db.query(Tag).filter(Tag.id.in_(tag_ids)).all()
    if len(tags) != len(tag_ids):
        raise HTTPException(status_code=400, detail="Geçersiz tag ID")
    return tags


# ── CREATE ────────────────────────────────────────────────────────────────────

@router.post("/", response_model=ArticleOut, status_code=status.HTTP_201_CREATED)
def create_article(
    body: ArticleCreate,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    tags = _resolve_tags(body.tag_ids, db)

    article = Article(
        id=str(uuid.uuid4()),
        author_id=current_user.id,
        title=body.title,
        subtitle=body.subtitle,
        content=body.content,
        cover_image_url=body.cover_image_url,
        status=body.status,
        slug=body.slug,
        reading_time_minutes=body.reading_time_minutes,
        tags=tags,
        # Eğer direkt published olarak kaydediliyorsa published_at doldur
        published_at=datetime.now(timezone.utc) if body.status == ArticleStatus.PUBLISHED else None,
    )

    db.add(article)
    db.commit()
    db.refresh(article)
    return article


# ── LIST ──────────────────────────────────────────────────────────────────────

@router.get("/", response_model=list[ArticleOut])
def list_articles(
    skip: int = 0,
    limit: int = 20,
    status: ArticleStatus | None = None,
    db: Session = Depends(get_db),
):
    q = db.query(Article)
    if status:
        q = q.filter(Article.status == status)
    return q.order_by(Article.created_at.desc()).offset(skip).limit(limit).all()


# ── GET ───────────────────────────────────────────────────────────────────────

@router.get("/{article_id}", response_model=ArticleOut)
def get_article(article_id: str, db: Session = Depends(get_db)):
    article = _get_or_404(article_id, db)
    # view_count artır
    article.view_count += 1
    db.commit()
    db.refresh(article)
    return article


# ── UPDATE ────────────────────────────────────────────────────────────────────

@router.patch("/{article_id}", response_model=ArticleOut)
def update_article(
    article_id: str,
    body: ArticleUpdate,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    article = _get_or_404(article_id, db)

    if article.author_id != current_user.id:
        raise HTTPException(status_code=403, detail="Bu makaleyi düzenleme yetkiniz yok")

    update_data = body.model_dump(exclude_unset=True)

    # tag_ids ayrıca işle
    if "tag_ids" in update_data:
        article.tags = _resolve_tags(update_data.pop("tag_ids"), db)

    # published_at sadece ilk kez PUBLISHED olunca set edilir
    if update_data.get("status") == ArticleStatus.PUBLISHED and not article.published_at:
        article.published_at = datetime.now(timezone.utc)

    for field, value in update_data.items():
        setattr(article, field, value)

    db.commit()
    db.refresh(article)
    return article


# ── DELETE ────────────────────────────────────────────────────────────────────

@router.delete("/{article_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_article(
    article_id: str,
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    article = _get_or_404(article_id, db)

    if article.author_id != current_user.id:
        raise HTTPException(status_code=403, detail="Bu makaleyi silme yetkiniz yok")

    db.delete(article)
    db.commit()