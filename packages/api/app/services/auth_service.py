import uuid
import logging
import re
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional

import httpx
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.user import User
from app.models.refresh_token import RefreshToken
from app.schemas.auth import RegisterRequest, LoginRequest, TokenResponse
from app.schemas.user import UserRead
from app.core.security import (
    hash_password, verify_password,
    create_access_token, create_refresh_token, decode_token,
)
from app.core.config import settings
from app.core.exceptions import (
    UnauthorizedException, ConflictException, NotFoundException
)

logger = logging.getLogger(__name__)


class AuthService:

    def __init__(self, db: AsyncSession):
        self.db = db

    # ── US-001: Kayit ────────────────────────────────────────────────────────

    async def register(self, req: RegisterRequest) -> TokenResponse:
        """US-001: E-posta ve sifre ile yeni kullanici olusturur."""
        # Duplicate kontrol
        existing_email = await self.db.execute(
            select(User).where(User.email == req.email)
        )
        if existing_email.scalar_one_or_none():
            raise ConflictException("Bu e-posta adresi zaten kayitli.")

        existing_username = await self.db.execute(
            select(User).where(User.username == req.username.lower())
        )
        if existing_username.scalar_one_or_none():
            raise ConflictException("Bu kullanici adi zaten alinmis.")

        # US-001: E-posta dogrulama JTI’si olustur
        verification_jti = str(uuid.uuid4())

        # Kullanici olustur (is_verified=False; dogrulama maili gonderilecek)
        user = User(
            id=str(uuid.uuid4()),
            email=req.email,
            username=req.username.lower(),
            hashed_password=hash_password(req.password),
            display_name=req.display_name or req.username,
            is_verified=False,
            email_verification_jti=verification_jti,
        )
        self.db.add(user)
        await self.db.flush()

        # US-001: Dogrulama token’i (24 saat gecerli)
        verification_token = create_access_token(
            data={"sub": user.id, "purpose": "email_verification", "jti": verification_jti},
            expires_delta=timedelta(hours=24),
        )

        # Prod'da burada e-posta gonderi̇lecek; dev modunda token response'a ekleniyor
        logger.info(f"[US-001] Dogrulama tokeni olusturuldu. user_id={user.id}")

        tokens = await self._issue_tokens(user)
        tokens.email_verification_sent = True
        if settings.DEBUG:
            tokens.dev_verification_token = verification_token

        return tokens

    # ── US-002: Giris ────────────────────────────────────────────────────────

    async def login(self, req: LoginRequest) -> TokenResponse:
        """E-posta ve sifre ile giris yapar, token cifti doner."""
        r = await self.db.execute(select(User).where(User.email == req.email))
        user = r.scalar_one_or_none()

        if not user or not verify_password(req.password, user.hashed_password):
            raise UnauthorizedException("E-posta veya sifre yanlis.")

        if not user.is_active:
            raise UnauthorizedException("Hesabiniz askiya alinmistir.")

        return await self._issue_tokens(user)

    # ── US-002: Google OAuth ──────────────────────────────────────────────────

    async def login_with_google(self, google_token: str) -> TokenResponse:
        """US-002: Google ID token ile kimlik dogrulamasi yapar ve token cifti uretir."""
        try:
            user_info = await self._validate_google_token(google_token)
        except Exception as e:
            logger.error(f"[US-002] Google token validation error: {str(e)}")
            raise UnauthorizedException("Gecersiz Google token.")

        email = user_info.get("email")
        if not email:
            raise UnauthorizedException("Google hesabinda e-posta bulunmuyor.")

        # US-002: Kullanici bul ya da olustur (mevcut hesapla merge)
        r = await self.db.execute(select(User).where(User.email == email))
        user = r.scalar_one_or_none()

        if not user:
            # — Yeni kullanici olustur —
            # Gecersiz karakter iceren prefix'leri temizle
            username = re.sub(r'[^a-z0-9_]', '', email.split("@")[0].lower()) or "user"
            base_username = username[:28]
            counter = 1
            while True:
                r2 = await self.db.execute(
                    select(User).where(User.username == username)
                )
                if not r2.scalar_one_or_none():
                    break
                username = f"{base_username}{counter}"
                counter += 1

            user = User(
                id=str(uuid.uuid4()),
                email=email,
                username=username,
                display_name=user_info.get("name", username),
                hashed_password="",  # Google hesabi icin sifre yok
                photo_url=user_info.get("picture"),  # Profil resmi
                is_active=True,
                is_verified=True,  # Google = e-posta zaten dogrulandi
            )
            self.db.add(user)
            await self.db.flush()
            logger.info(f"[US-002] Yeni kullanici Google OAuth ile olusturuldu: {user.id}")
        else:
            # — Mevcut hesapla merge (US-002) —
            if user_info.get("name") and not user.display_name:
                user.display_name = user_info["name"]
            # Google profil resmini guncelle (henuz yoksa)
            if user_info.get("picture") and not user.photo_url:
                user.photo_url = user_info["picture"]
            # Google ile giris = e-posta dogrulanmis sayilir
            if not user.is_verified:
                user.is_verified = True
            if not user.is_active:
                user.is_active = True
            await self.db.flush()
            logger.info(f"[US-002] Mevcut kullanici Google OAuth ile giris yapti: {user.id}")

        return await self._issue_tokens(user)

    async def _validate_google_token(self, token: str) -> dict:
        """US-002: Google ID token'ini oauth2.googleapis.com/tokeninfo ile dogrular."""
        if not settings.GOOGLE_CLIENT_ID:
            raise UnauthorizedException("Google OAuth sunucu tarafinda yapilandirilmamis.")

        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                resp = await client.get(
                    "https://oauth2.googleapis.com/tokeninfo",
                    params={"id_token": token},
                )

            if resp.status_code != 200:
                logger.warning(f"[US-002] Google tokeninfo {resp.status_code}: {resp.text[:200]}")
                raise UnauthorizedException("Google token dogrulamasi basarisiz.")

            token_info = resp.json()

            # Audience dogrulamasi: 'aud' veya 'azp' Flutter client ID ile eslesmeli
            audience = token_info.get("aud") or token_info.get("azp")
            if audience != settings.GOOGLE_CLIENT_ID:
                logger.warning(f"[US-002] Token audience mismatch: {audience}")
                raise UnauthorizedException("Token audience'i eslesmediyor.")

            # E-posta dogrulanmis olmali
            if token_info.get("email_verified") not in (True, "true"):
                raise UnauthorizedException("Google e-posta adresi dogrulanmamis.")

            return token_info
        except httpx.RequestError as e:
            logger.error(f"[US-002] Google API request error: {str(e)}")
            raise UnauthorizedException("Google dogrulama servisi erisilemedi.")

    # ── US-004: Cikis ────────────────────────────────────────────────────────

    async def logout(self, refresh_token: str) -> None:
        """Refresh token'i iptal eder."""
        r = await self.db.execute(
            select(RefreshToken).where(RefreshToken.token == refresh_token)
        )
        token_obj = r.scalar_one_or_none()
        if token_obj:
            token_obj.is_revoked = True
            await self.db.flush()

    async def logout_all(self, user_id: str) -> None:
        """Kullanicinin tum refresh token'larini iptal eder (tum cihazlardan cikis)."""
        r = await self.db.execute(
            select(RefreshToken).where(
                RefreshToken.user_id == user_id,
                RefreshToken.is_revoked == False,
            )
        )
        for token_obj in r.scalars().all():
            token_obj.is_revoked = True
        await self.db.flush()

    # ── Token Yenileme ───────────────────────────────────────────────────────

    async def refresh(self, refresh_token: str) -> TokenResponse:
        """Gecerli refresh token ile yeni token cifti uretir."""
        r = await self.db.execute(
            select(RefreshToken).where(RefreshToken.token == refresh_token)
        )
        token_obj = r.scalar_one_or_none()

        if not token_obj or token_obj.is_revoked:
            raise UnauthorizedException("Gecersiz veya suresi dolmus token.")

        if token_obj.expires_at < datetime.now(timezone.utc):
            raise UnauthorizedException("Refresh token suresi dolmus. Lutfen tekrar giris yapin.")

        # Eski token'i iptal et (rotation)
        token_obj.is_revoked = True
        await self.db.flush()

        user = await self.db.get(User, token_obj.user_id)
        if not user or not user.is_active:
            raise UnauthorizedException("Kullanici bulunamadi veya askiya alindi.")

        return await self._issue_tokens(user)

    # ── US-003: Sifre Sifirlama ──────────────────────────────────────────────

    async def forgot_password(self, email: str) -> str:
        """
        US-003: Sifre sifirlama token'i uretir.
        - Token 24 saat gecerlidir (US-003 gerekliligi).
        - Her yeni istek onceki aktif token'lari gecersiz kilar (tek kullanimlik).
        - Gercek uygulamada bu token e-posta ile gonderilir.
        - Dev modunda response'da dogrudan doner.
        """
        r = await self.db.execute(select(User).where(User.email == email))
        user = r.scalar_one_or_none()

        # Guvenlik: kullanici yoksa bile basari mesaji don (email enumeration onleme)
        if not user:
            return "KULLANICI_YOK"

        # Onceki sifre sifirlama token'larini iptal et (tek kullanimlik) + yeni JTI uret
        jti = str(uuid.uuid4())

        # 24 saatlik sifre sifirlama token'i — JTI ile tek kullanimlik (US-003)
        reset_token = create_access_token(
            data={"sub": user.id, "purpose": "password_reset", "jti": jti},
            expires_delta=timedelta(hours=24),
        )

        # Gecerli JTI'yi kullaniciya kaydet (onceki token'i otomatik geçersiz kilar)
        user.password_reset_jti = jti
        await self.db.flush()

        return reset_token

    async def reset_password(self, token: str, new_password: str) -> None:
        """US-003: Token gecerliyse sifreyi sifirlar. Token tek kullanimlidir."""
        payload = decode_token(token)

        if not payload or payload.get("purpose") != "password_reset":
            raise UnauthorizedException("Gecersiz veya suresi dolmus sifirlama baglantisi.")

        user = await self.db.get(User, payload["sub"])
        if not user:
            raise NotFoundException("Kullanici")

        # Tek kullanimlik kontrol: JTI eslesiyor mu?
        token_jti = payload.get("jti")
        if not token_jti or user.password_reset_jti != token_jti:
            raise UnauthorizedException("Bu sifirlama baglantisi daha once kullanilmis veya gecersiz kilindi.")

        user.hashed_password = hash_password(new_password)
        # JTI'yi temizle — token artik tek kullanimlik olarak tuketildi
        user.password_reset_jti = None
        # Tum refresh token'lari iptal et (sifre degisince tum oturumlar kapanir)
        await self.logout_all(user.id)
        await self.db.flush()

    # ── Me ───────────────────────────────────────────────────────────────────

    async def get_current_user_from_token(self, token: str) -> User:
        payload = decode_token(token)
        if not payload or payload.get("type") != "access":
            raise UnauthorizedException("Gecersiz token.")

        user = await self.db.get(User, payload["sub"])
        if not user or not user.is_active:
            raise UnauthorizedException("Kullanici bulunamadi.")
        return user

    # ── US-001: E-posta dogrulama ──────────────────────────────────────────────

    async def verify_email(self, token: str) -> None:
        """US-001: E-posta dogrulama token’ini dogrular ve is_verified=True yapılır."""
        payload = decode_token(token)
        if not payload or payload.get("purpose") != "email_verification":
            raise UnauthorizedException("Gecersiz veya suresi dolmus dogrulama baglantisi.")

        user = await self.db.get(User, payload["sub"])
        if not user:
            raise UnauthorizedException("Kullanici bulunamadi.")

        token_jti = payload.get("jti")
        if not token_jti or user.email_verification_jti != token_jti:
            raise UnauthorizedException("Bu dogrulama baglantisi daha once kullanilmis veya gecersiz kilindi.")

        user.is_verified = True
        user.email_verification_jti = None  # Tek kullanimlik: kullandiktan sonra temizle
        await self.db.flush()
        logger.info(f"[US-001] E-posta dogrulandi. user_id={user.id}")

    # ── Yardimci ────────────────────────────────────────────────────────────

    async def _issue_tokens(self, user: User) -> TokenResponse:
        """Access + Refresh token cifti uretir ve DB'ye kaydeder."""
        access_token = create_access_token({"sub": user.id})
        refresh_token_str = create_refresh_token({"sub": user.id})

        # Refresh token'i DB'ye kaydet
        refresh_obj = RefreshToken(
            id=str(uuid.uuid4()),
            token=refresh_token_str,
            user_id=user.id,
            expires_at=datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
        )
        self.db.add(refresh_obj)
        await self.db.flush()

        return TokenResponse(
            access_token=access_token,
            refresh_token=refresh_token_str,
        )