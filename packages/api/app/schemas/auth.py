import re
from pydantic import BaseModel, EmailStr, field_validator


class RegisterRequest(BaseModel):
    email: EmailStr
    username: str
    password: str
    display_name: str | None = None

    @field_validator('email')
    @classmethod
    def validate_email_format(cls, v: str) -> str:
        """US-001: E-posta format dogrulamasi."""
        pattern = r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$'
        if not re.match(pattern, v):
            raise ValueError('Gecersiz e-posta formati.')
        return v.lower()

    @field_validator('password')
    @classmethod
    def validate_password_strength(cls, v: str) -> str:
        """US-001: Sifre min 8 karakter, 1 buyuk harf ve 1 rakam zorunlu."""
        if len(v) < 8:
            raise ValueError('Sifre en az 8 karakter olmalidir.')
        if not re.search(r'[A-Z]', v):
            raise ValueError('Sifre en az 1 buyuk harf icermelidir.')
        if not re.search(r'[0-9]', v):
            raise ValueError('Sifre en az 1 rakam icermelidir.')
        return v

    @field_validator('username')
    @classmethod
    def validate_username(cls, v: str) -> str:
        v = v.strip()
        if len(v) < 3:
            raise ValueError('Kullanici adi en az 3 karakter olmalidir.')
        if len(v) > 30:
            raise ValueError('Kullanici adi en fazla 30 karakter olabilir.')
        if not re.match(r'^[a-zA-Z0-9_]+$', v):
            raise ValueError('Kullanici adi yalnizca harf, rakam ve alt cizgi icerebilir.')
        return v.lower()


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    # US-001: Dogrulama bilgisi
    email_verification_sent: bool = False
    dev_verification_token: str | None = None  # Yalnizca DEBUG modunda; prod'da None


class RefreshRequest(BaseModel):
    refresh_token: str


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    token: str
    new_password: str


class VerifyEmailRequest(BaseModel):
    token: str