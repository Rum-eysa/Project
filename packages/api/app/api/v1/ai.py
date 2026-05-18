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
