from fastapi import APIRouter, Query
from app.api.dependencies import CurrentUser, DBSession
from app.schemas.base import ResponseEnvelope, ok
from app.schemas.notification import (
    NotificationPreferences,
    NotificationRead,
    NotificationUpdate,
)
from app.services.notification_service import NotificationService

router = APIRouter()


@router.get(
    "/",
    response_model=ResponseEnvelope[list[NotificationRead]],
    summary="US-017 — Bildirim merkezi",
)
async def get_notifications(
    current_user: CurrentUser,
    db: DBSession,
    unread_only: bool = Query(False),
    type: str | None = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
):
    svc = NotificationService(db)
    notifications = await svc.get_user_notifications(
        current_user.id,
        unread_only=unread_only,
        notif_type=type,
        skip=skip,
        limit=limit,
    )
    unread_count = await svc.count_unread(current_user.id)
    return ok(
        [NotificationRead.model_validate(n) for n in notifications],
        meta={"skip": skip, "limit": limit, "unread_count": unread_count},
    )


@router.get(
    "/unread-count",
    response_model=ResponseEnvelope[dict],
    summary="US-017 — Okunmamış bildirim sayısı",
)
async def get_unread_count(current_user: CurrentUser, db: DBSession):
    svc = NotificationService(db)
    return ok({"unread_count": await svc.count_unread(current_user.id)})


@router.post(
    "/mark-all-read",
    response_model=ResponseEnvelope[dict],
    summary="Tüm bildirimleri oku olarak işaretle",
)
async def mark_all_as_read(
    current_user: CurrentUser,
    db: DBSession,
):
    svc = NotificationService(db)
    await svc.mark_all_as_read(current_user.id)
    return ok({"message": "Tüm bildirimler okundu olarak işaretlendi."})


@router.get(
    "/preferences",
    response_model=ResponseEnvelope[NotificationPreferences],
    summary="US-017 — Bildirim tercihleri",
)
async def get_notification_preferences(current_user: CurrentUser, db: DBSession):
    svc = NotificationService(db)
    enabled = await svc.get_preferences(current_user.id)
    return ok(NotificationPreferences(email_notifications_enabled=enabled))


@router.patch(
    "/preferences",
    response_model=ResponseEnvelope[NotificationPreferences],
    summary="US-017 — Bildirim tercihlerini güncelle",
)
async def update_notification_preferences(
    body: NotificationPreferences,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = NotificationService(db)
    enabled = await svc.update_preferences(
        current_user.id,
        body.email_notifications_enabled,
    )
    return ok(NotificationPreferences(email_notifications_enabled=enabled))


@router.patch(
    "/{notification_id}",
    response_model=ResponseEnvelope[NotificationRead],
    summary="Bildirimi oku olarak işaretle",
)
async def mark_as_read(
    notification_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    svc = NotificationService(db)
    notification = await svc.mark_as_read(notification_id, current_user.id)
    return ok(NotificationRead.model_validate(notification))
