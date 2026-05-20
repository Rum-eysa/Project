from fastapi import APIRouter, Query
from app.api.dependencies import CurrentUser, DBSession
from app.schemas.base import ResponseEnvelope, ok
from app.schemas.article import TagRead, ArticleListItem
from app.services.tag_service import TagService

router = APIRouter()


@router.get(
    "/",
    response_model=ResponseEnvelope[list[TagRead]],
    summary="US-011 — Tüm etiketler",
)
async def list_tags(
    db: DBSession,
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=200),
):
    svc = TagService(db)
    tags = await svc.list_tags(skip=skip, limit=limit)
    return ok([TagRead.model_validate(tag) for tag in tags])


@router.get(
    "/trending",
    response_model=ResponseEnvelope[list[TagRead]],
    summary="US-011 — Trending etiketler",
)
async def trending_tags(db: DBSession, limit: int = Query(10, ge=1, le=50)):
    svc = TagService(db)
    tags = await svc.get_trending_tags(limit=limit)
    return ok([TagRead.model_validate(tag) for tag in tags])


@router.get(
    "/{tag_name}/articles",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="US-011 — Etikete ait makaleler",
)
async def tag_articles(tag_name: str, db: DBSession):
    svc = TagService(db)
    articles = await svc.get_articles_by_tag(tag_name)
    return ok([ArticleListItem.model_validate(article) for article in articles])


@router.post(
    "/{tag_id}/follow",
    response_model=ResponseEnvelope[dict],
    summary="US-010 — Etiket takip et",
)
async def follow_tag(
    tag_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = TagService(db)
    await svc.follow_tag(user_id=current_user.id, tag_id=tag_id)
    return ok({"message": "Etiket takip edildi."})


@router.delete(
    "/{tag_id}/follow",
    response_model=ResponseEnvelope[dict],
    summary="US-010 — Etiket takibi bırak",
)
async def unfollow_tag(
    tag_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = TagService(db)
    await svc.unfollow_tag(user_id=current_user.id, tag_id=tag_id)
    return ok({"message": "Etiket takibi bırakıldı."})


@router.get(
    "/followed/mine",
    response_model=ResponseEnvelope[list[TagRead]],
    summary="US-010 — Takip edilen etiketler",
)
async def my_followed_tags(
    current_user: CurrentUser,
    db: DBSession,
):
    svc = TagService(db)
    tags = await svc.get_followed_tags(user_id=current_user.id)
    return ok([TagRead.model_validate(tag) for tag in tags])
