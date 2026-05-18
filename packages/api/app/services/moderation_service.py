import httpx
import json
import logging
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from app.core.config import settings
from app.models.article import Article
from app.models.moderation_setting import ModerationSetting

logger = logging.getLogger("app.moderation")

DEFAULT_RULESET = """Sistem kuralları şunlardır:
1. Nefret Söylemi: Şiddet içeren, ayrımcı veya nefret dolu içerikleri engelle (Çok Yüksek Risk).
2. Şiddet ve Taciz: Kişileri veya grupları hedef alan tehdit veya şiddet söylemlerini engelle (Çok Yüksek Risk).
3. Spam ve Dolandırıcılık: Reklam, manipülasyon veya aldatıcı spam içerikleri belirle (Orta/Yüksek Risk).
4. Clickbait ve Yanıltıcı Başlıklar: Okuyucuyu aldatmaya yönelik yanıltıcı başlıkları belirle (Düşük/Orta Risk).
5. Yetişkin/Müstehcen İçerik: Pornografik veya müstehcen içerikleri engelle (Çok Yüksek Risk)."""

class ModerationService:
    def __init__(self, db: AsyncSession):
        self.db = db

    async def get_or_create_ruleset(self) -> str:
        """Kural setini veritabanından getirir, yoksa varsayılanı oluşturur."""
        r = await self.db.execute(select(ModerationSetting).limit(1))
        setting = r.scalar_one_or_none()
        if not setting:
            setting = ModerationSetting(ruleset=DEFAULT_RULESET)
            self.db.add(setting)
            await self.db.flush()
        return setting.ruleset

    async def update_ruleset(self, new_ruleset: str) -> str:
        """Kural setini günceller."""
        r = await self.db.execute(select(ModerationSetting).limit(1))
        setting = r.scalar_one_or_none()
        if not setting:
            setting = ModerationSetting(ruleset=new_ruleset)
            self.db.add(setting)
        else:
            setting.ruleset = new_ruleset
        await self.db.flush()
        return setting.ruleset

    async def moderate_article(self, article_id: str) -> bool:
        """Makaleyi Gemini AI ile otomatik moderasyon süzgecinden geçirir."""
        if not settings.GEMINI_API_KEY:
            logger.error("Gemini API Key is not configured.")
            return False

        r = await self.db.execute(select(Article).where(Article.id == article_id))
        article = r.scalar_one_or_none()
        if not article:
            logger.error(f"Article not found for moderation: {article_id}")
            return False

        ruleset = await self.get_or_create_ruleset()

        prompt = f"""Aşağıdaki kurallara göre verilen metni analiz et:
{ruleset}

Metin:
[BAŞLIK]
{article.title}

[ALT BAŞLIK]
{article.subtitle or ""}

[İÇERİK]
{article.content}

Görevin:
Bu yazıyı kurallara göre analiz et ve 0 ile 100 arasında bir risk skoru (risk_score) ver (0: Tamamen Güvenli, 100: Aşırı Zararlı).
Eğer risk_score >= 50 ise status "flagged", aksi takdirde "approved" olmalı.
Ayrıca neden bu skoru verdiğini açıklayan kısa ve net bir Türkçe gerekçe (reason) yaz.
Yanıtı tam olarak aşağıdaki JSON formatında döndür (başka hiçbir giriş, tırnak işareti, markdown süslemesi veya açıklama ekleme, sadece saf JSON dön):
{{
    "risk_score": <float>,
    "status": "approved" | "flagged",
    "reason": "<gerekçe>"
}}"""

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
                    logger.error(f"Gemini API Error in moderation: {response.status_code} - {response.text}")
                    return False

                res_data = response.json()
                try:
                    result_text = res_data["candidates"][0]["content"]["parts"][0]["text"].strip()
                    # Markdown kod bloğunu temizle (```json ... ``` gibi dönebilir)
                    if result_text.startswith("```"):
                        lines = result_text.split("\n")
                        if lines[0].startswith("```"):
                            lines = lines[1:]
                        if lines[-1].startswith("```"):
                            lines = lines[:-1]
                        result_text = "\n".join(lines).strip()

                    moderation_result = json.loads(result_text)
                    article.moderation_score = float(moderation_result.get("risk_score", 0.0))
                    article.moderation_status = moderation_result.get("status", "approved")
                    article.moderation_reason = moderation_result.get("reason", "")
                    await self.db.flush()
                    logger.info(f"Article {article_id} moderated successfully. Score: {article.moderation_score}, Status: {article.moderation_status}")
                    return True
                except Exception as e:
                    logger.error(f"Failed to parse moderation JSON: {e}. Raw response: {result_text}")
                    return False
        except Exception as e:
            logger.error(f"Error during article moderation: {e}")
            return False
