import httpx
import logging

logger = logging.getLogger("app.ai")
from fastapi import APIRouter
from app.api.dependencies import CurrentUser
from app.core.config import settings
from app.core.exceptions import AppException
from app.schemas.base import ResponseEnvelope, ok
from app.schemas.ai import AIRequest, AIResponse

router = APIRouter()

@router.post(
    "/assist",
    response_model=ResponseEnvelope[AIResponse],
    summary="US-028 — AI Yazı Asistanı (Editör)",
)
async def ai_assist(
    body: AIRequest,
    current_user: CurrentUser,
):
    if not settings.GEMINI_API_KEY:
        raise AppException(
            status_code=500,
            error_code="CONFIG_ERROR",
            message="Gemini API Key is not configured in settings."
        )

    action = body.action.lower()
    text = body.text.strip()
    
    if not text:
        raise AppException(
            status_code=400,
            error_code="VALIDATION_ERROR",
            message="Metin boş olamaz."
        )

    prompt = ""
    if action == "suggest_title":
        prompt = (
            "Aşağıdaki yazı/metin için yaratıcı, ilgi çekici ve SEO uyumlu 5 adet başlık önerisi yaz. "
            "Başlıkları Türkçe ve doğrudan listelenmiş olarak ver (başka açıklama veya giriş cümlesi yazma, "
            "sadece her satırda bir başlık olacak şekilde düz metin olarak listele):\n\n"
            f"[METİN]\n{text}"
        )
    elif action == "continue_writing":
        prompt = (
            "Aşağıda verilen metnin devamını yaz. Yazının üslubuna, diline ve akışına tam olarak sadık kal. "
            "Sadece devam metnini dön, herhangi bir açıklama, giriş veya tırnak işareti ekleme:\n\n"
            f"[METİN]\n{text}"
        )
    elif action == "shorten":
        prompt = (
            "Aşağıdaki metni anlamını kaybetmeden daha kısa, öz ve net olacak şekilde özetle/kısalt. "
            "Sadece kısaltılmış metni dön, herhangi bir açıklama veya giriş ekleme:\n\n"
            f"[METİN]\n{text}"
        )
    elif action == "change_tone":
        tone_map = {
            "professional": "profesyonel ve resmi",
            "casual": "samimi ve günlük",
            "exciting": "heyecan verici ve enerjik",
            "empathetic": "empatik ve anlayışlı",
            "academic": "akademik ve bilimsel"
        }
        tone_val = body.tone or "professional"
        tone_desc = tone_map.get(tone_val.lower(), "profesyonel")
        prompt = (
            f"Aşağıdaki metni {tone_desc} bir tonda yeniden yaz. Metnin özündeki mesajı koru. "
            "Sadece yeniden yazılmış metni dön, herhangi bir açıklama veya giriş ekleme:\n\n"
            f"[METİN]\n{text}"
        )
    elif action == "summarize_subtitle":
        prompt = (
            "Aşağıdaki makale/yazı metnini en fazla 160 karakter olacak şekilde, okuyucunun ilgisini çekecek kısa bir özet/alt başlık (subtitle) olarak özetle. "
            "Kesinlikle 160 karakter sınırını aşma. Herhangi bir açıklama, giriş, tırnak işareti, 'Alt Başlık:' veya 'Özet:' gibi ibareler ekleme. "
            "Sadece doğrudan alt başlık olarak kullanılacak tek cümlelik özet metnini döndür:\n\n"
            f"[METİN]\n{text}"
        )
    else:
        raise AppException(
            status_code=400,
            error_code="INVALID_ACTION",
            message=f"Geçersiz AI aksiyonu: {action}. Geçerli aksiyonlar: suggest_title, continue_writing, shorten, change_tone, summarize_subtitle"
        )

    # Call Gemini 2.5 Flash API
    url = f"{settings.GEMINI_API_URL}/models/{settings.GEMINI_MODEL}:generateContent?key={settings.GEMINI_API_KEY}"
    payload = {
        "contents": [{
            "parts": [{"text": prompt}]
        }]
    }

    try:
        async with httpx.AsyncClient(timeout=30.0) as client:
            response = await client.post(url, json=payload)
            
            if response.status_code != 200:
                logger.error(f"Gemini API error response: {response.status_code} - {response.text}")
                error_detail = response.text
                raise AppException(
                    status_code=502,
                    error_code="GEMINI_API_ERROR",
                    message="Gemini API hatası alındı.",
                    details={"error": error_detail}
                )
            
            res_data = response.json()
            
            try:
                result_text = res_data["candidates"][0]["content"]["parts"][0]["text"].strip()
            except (KeyError, IndexError, TypeError) as e:
                raise AppException(
                    status_code=502,
                    error_code="INVALID_AI_RESPONSE",
                    message="AI servisi geçersiz bir yanıt formatı döndü.",
                    details={"raw_response": res_data}
                )
                
            return ok(AIResponse(result=result_text))

    except httpx.RequestError as e:
        raise AppException(
            status_code=504,
            error_code="NETWORK_ERROR",
            message="AI servisine ulaşılamadı.",
            details={"error": str(e)}
        )


# ── US-032: AI Destekli İçerik Moderasyonu Endpoints ─────────────────────────

from sqlalchemy import select
from sqlalchemy.orm import selectinload
from app.models.article import Article, ArticleStatus
from app.api.dependencies import DBSession
from app.schemas.ai import RulesetRequest, ModerationQueueItem
from app.services.moderation_service import ModerationService

@router.get(
    "/moderation/queue",
    response_model=ResponseEnvelope[list[ModerationQueueItem]],
    summary="Yüksek riskli içeriklerin kuyruğun başında yer aldığı moderasyon sırası",
)
async def get_moderation_queue(
    current_user: CurrentUser,
    db: DBSession,
):
    # Tüm yayınlanmış makaleleri moderasyon risk skoruna göre yüksekten düşüğe doğru sırala
    r = await db.execute(
        select(Article)
        .where(Article.status == ArticleStatus.PUBLISHED)
        .order_by(Article.moderation_score.desc())
        .options(selectinload(Article.author))
    )
    articles = r.scalars().all()
    
    queue_items = []
    for a in articles:
        queue_items.append(
            ModerationQueueItem(
                id=a.id,
                title=a.title,
                author_name=a.author.display_name or a.author.username,
                moderation_score=a.moderation_score,
                moderation_status=a.moderation_status,
                moderation_reason=a.moderation_reason,
                published_at=a.published_at.isoformat() if a.published_at else None,
            )
        )
    return ok(queue_items)


@router.get(
    "/moderation/ruleset",
    response_model=ResponseEnvelope[dict],
    summary="Aktif moderasyon kural setini döner",
)
async def get_moderation_ruleset(
    current_user: CurrentUser,
    db: DBSession,
):
    mod_svc = ModerationService(db)
    ruleset = await mod_svc.get_or_create_ruleset()
    return ok({"ruleset": ruleset})


@router.post(
    "/moderation/ruleset",
    response_model=ResponseEnvelope[dict],
    summary="Moderasyon kural setini günceller",
)
async def update_moderation_ruleset(
    body: RulesetRequest,
    current_user: CurrentUser,
    db: DBSession,
):
    mod_svc = ModerationService(db)
    ruleset = await mod_svc.update_ruleset(body.ruleset)
    return ok({"ruleset": ruleset, "message": "Kural seti başarıyla güncellendi."})


@router.post(
    "/moderation/remoderate/{article_id}",
    response_model=ResponseEnvelope[dict],
    summary="Belirtilen makaleyi mevcut kurallarla yeniden değerlendirir",
)
async def remoderate_article(
    article_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    mod_svc = ModerationService(db)
    success = await mod_svc.moderate_article(article_id)
    if success:
        # Son güncel halini getir
        r = await db.execute(select(Article).where(Article.id == article_id))
        article = r.scalar_one()
        return ok({
            "message": "Makale yeniden değerlendirildi.",
            "moderation_score": article.moderation_score,
            "moderation_status": article.moderation_status,
            "moderation_reason": article.moderation_reason,
        })
    else:
        raise AppException(
            status_code=500,
            error_code="MODERATION_FAILED",
            message="Yeniden değerlendirme başarısız oldu."
        )


# ── US-025: Admin Moderasyon Rapor Yönetimi Endpoints ────────────────────────

from app.models.report import Report
from app.models.notification import Notification
from app.schemas.ai import ReportQueueItem
from pydantic import BaseModel

class ReportActionRequest(BaseModel):
    action: str  # remove, warn, dismiss
    warning_message: Optional[str] = None

@router.get(
    "/moderation/reports",
    response_model=ResponseEnvelope[list[ReportQueueItem]],
    summary="Tüm kullanıcı raporlarını döner (Bekleyenler öncelikli)",
)
async def get_moderation_reports(
    current_user: CurrentUser,
    db: DBSession,
):
    # Raporları bekleyenler önce gelecek ve en yeni en üstte olacak şekilde getir
    r = await db.execute(
        select(Report)
        .options(
            selectinload(Report.article).selectinload(Article.author),
            selectinload(Report.user)
        )
        .order_by(
            # pending olanlar başa
            Report.status == "resolved",
            Report.status == "dismissed",
            Report.created_at.desc()
        )
    )
    reports = r.scalars().all()

    queue_items = []
    for rep in reports:
        a = rep.article
        if not a:
            continue
        
        queue_items.append(
            ReportQueueItem(
                id=rep.id,
                article_id=rep.article_id,
                article_title=a.title,
                author_name=a.author.display_name or a.author.username,
                reporter_name=rep.user.display_name or rep.user.username,
                reason=rep.reason,
                status=rep.status,
                created_at=rep.created_at.isoformat(),
                moderation_score=a.moderation_score,
                moderation_status=a.moderation_status,
                moderation_reason=a.moderation_reason,
            )
        )
    return ok(queue_items)


@router.post(
    "/moderation/reports/{report_id}/action",
    response_model=ResponseEnvelope[dict],
    summary="Raporlanan içerik için kaldırma, uyarı veya iptal aksiyonu alır",
)
async def take_report_action(
    report_id: str,
    body: ReportActionRequest,
    current_user: CurrentUser,
    db: DBSession,
):
    r = await db.execute(
        select(Report)
        .where(Report.id == report_id)
        .options(selectinload(Report.article))
    )
    report = r.scalar_one_or_none()
    if not report:
        raise AppException(status_code=404, error_code="REPORT_NOT_FOUND", message="Rapor bulunamadı.")

    article = report.article
    if not article:
        raise AppException(status_code=404, error_code="ARTICLE_NOT_FOUND", message="Raporlanan makale bulunamadı.")

    action = body.action.lower()

    if action == "remove":
        # Makaleyi arşivle/kaldır
        article.status = ArticleStatus.ARCHIVED
        report.status = "resolved"
        await db.commit()
        return ok({"message": "İçerik başarıyla yayından kaldırıldı (arşivlendi)."})

    elif action == "warn":
        # Yazara uyarı bildirimi gönder
        warning_text = body.warning_message or f"Yayınladığınız '{article.title}' başlıklı makaleniz topluluk kurallarımızı ihlal ettiği gerekçesiyle raporlanmıştır. Lütfen içeriğinizi düzenleyin."
        
        notification = Notification(
            id=str(uuid.uuid4()),
            user_id=article.author_id,
            type="warning",
            title="İçerik Moderasyon Uyarısı ⚠️",
            message=warning_text,
            related_article_id=article.id
        )
        db.add(notification)
        report.status = "resolved"
        await db.commit()
        return ok({"message": "Yazara moderasyon uyarısı başarıyla iletildi."})

    elif action == "dismiss":
        # Raporu iptal et/yoksay
        report.status = "dismissed"
        await db.commit()
        return ok({"message": "Rapor başarıyla reddedildi ve iptal edildi."})

    else:
        raise AppException(status_code=400, error_code="INVALID_ACTION", message="Geçersiz moderasyon aksiyonu.")


# ── US-026: Admin Kullanıcı Yönetimi Endpoints ───────────────────────────────

from app.models.user import User
from app.schemas.ai import UserAdminListItem
from sqlalchemy import or_

class UserSuspendRequest(BaseModel):
    suspend: bool

@router.get(
    "/moderation/users",
    response_model=ResponseEnvelope[list[UserAdminListItem]],
    summary="Tüm kullanıcıları listeler veya arar (E-posta/kullanıcı adı/ad)",
)
async def get_moderation_users(
    current_user: CurrentUser,
    db: DBSession,
    search: Optional[str] = Query(None, description="Arama kelimesi"),
):
    stmt = select(User)
    if search:
        search_filter = f"%{search}%"
        stmt = stmt.where(
            or_(
                User.email.ilike(search_filter),
                User.username.ilike(search_filter),
                User.display_name.ilike(search_filter)
            )
        )
    
    stmt = stmt.order_by(User.created_at.desc())
    r = await db.execute(stmt)
    users = r.scalars().all()
    
    return ok([
        UserAdminListItem(
            id=u.id,
            email=u.email,
            username=u.username,
            display_name=u.display_name,
            is_active=u.is_active,
            created_at=u.created_at.isoformat()
        )
        for u in users
    ])


@router.post(
    "/moderation/users/{user_id}/suspend",
    response_model=ResponseEnvelope[dict],
    summary="Kullanıcı hesabını askıya alır veya askıdan indirir",
)
async def suspend_moderation_user(
    user_id: str,
    body: UserSuspendRequest,
    current_user: CurrentUser,
    db: DBSession,
):
    r = await db.execute(select(User).where(User.id == user_id))
    user = r.scalar_one_or_none()
    if not user:
        raise AppException(status_code=404, error_code="USER_NOT_FOUND", message="Kullanıcı bulunamadı.")
    
    # Kendi kendini askıya almayı engelle
    if user.id == current_user.id:
        raise AppException(status_code=400, error_code="SELF_SUSPENSION", message="Kendi hesabınızı askıya alamazsınız.")
        
    user.is_active = not body.suspend
    await db.commit()
    
    status_msg = "askıya alındı" if body.suspend else "aktif hale getirildi"
    return ok({"message": f"Kullanıcı hesabı başarıyla {status_msg}."})


@router.delete(
    "/moderation/users/{user_id}",
    response_model=ResponseEnvelope[dict],
    summary="Kullanıcı hesabını kalıcı olarak siler",
)
async def delete_moderation_user(
    user_id: str,
    current_user: CurrentUser,
    db: DBSession,
):
    r = await db.execute(select(User).where(User.id == user_id))
    user = r.scalar_one_or_none()
    if not user:
        raise AppException(status_code=404, error_code="USER_NOT_FOUND", message="Kullanıcı bulunamadı.")
    
    # Kendi kendini silmeyi engelle
    if user.id == current_user.id:
        raise AppException(status_code=400, error_code="SELF_DELETION", message="Kendi hesabınızı silemezsiniz.")
        
    await db.delete(user)
    await db.commit()
    
    return ok({"message": "Kullanıcı hesabı ve tüm ilişkili verileri kalıcı olarak silindi."})
