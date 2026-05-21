from fastapi import APIRouter
from app.api.dependencies import CurrentUser, DBSession
from app.services.user_service import UserService
from app.services.article_service import ArticleService
from app.services.follow_service import FollowService
from app.schemas.base import ResponseEnvelope, ok
from app.schemas.user import UserRead, UserUpdate
from app.schemas.article import ArticleListItem
from app.core.exceptions import NotFoundException

router = APIRouter()


async def _user_read_with_follow_stats(user, db: DBSession, viewer_id: str | None = None) -> UserRead:
    follow_svc = FollowService(db)
    return UserRead.model_validate(user).model_copy(
        update={
            "follower_count": await follow_svc.get_follower_count(user.id),
            "following_count": await follow_svc.get_following_count(user.id),
            "is_following": (
                await follow_svc.is_following(viewer_id, user.id)
                if viewer_id and viewer_id != user.id
                else False
            ),
        }
    )


@router.get("/me", response_model=ResponseEnvelope[UserRead])
async def get_my_profile(current_user: CurrentUser, db: DBSession):
    return ok(await _user_read_with_follow_stats(current_user, db))


@router.patch(
    "/me",
    response_model=ResponseEnvelope[UserRead],
    summary="US-020 — Profil duzenle",
)
async def update_my_profile(
    body: UserUpdate,
    current_user: CurrentUser,
    db: DBSession,
):
    """
    display_name, bio, photo_url guncellenir.
    US-020 Profil Duzenleme.
    """
    svc = UserService(db)
    user = await svc.update(current_user.id, body)
    return ok(await _user_read_with_follow_stats(user, db))


@router.get("/{username}", response_model=ResponseEnvelope[UserRead])
async def get_user_profile(username: str, db: DBSession):
    svc = UserService(db)
    user = await svc.get_by_username(username)
    if not user:
        raise NotFoundException("Kullanici", username)
    return ok(await _user_read_with_follow_stats(user, db))


@router.get(
    "/{username}/articles",
    response_model=ResponseEnvelope[list[ArticleListItem]],
    summary="Yazarin makaleleri",
)
async def get_user_articles(username: str, db: DBSession):
    user_svc = UserService(db)
    user = await user_svc.get_by_username(username)
    if not user:
        raise NotFoundException("Kullanici", username)

    article_svc = ArticleService(db)
    articles = await article_svc.get_by_author(author_id=user.id)
    return ok([ArticleListItem.model_validate(a) for a in articles])
