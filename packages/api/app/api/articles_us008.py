"""
US-008: Yazı Düzenleme & Silme - Edit, Delete, and History management
"""
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.schemas.envelope import ResponseEnvelope
from app.core.database import get_db_session
from app.api.dependencies import get_current_user
from app.schemas.article import ArticleUpdate, ArticleRead
from app.schemas.article_history import ArticleHistoryRead, ArticleDeleteResponse
from app.services.article_service import ArticleService
from app.core.exceptions import NotFoundException, ForbiddenException

router = APIRouter(prefix="/articles", tags=["Articles - US-008"])


@router.patch("/{article_id}", response_model=ArticleRead)
async def update_article(
    article_id: str,
    body: ArticleUpdate,
    change_summary: Optional[str] = None,
    db: AsyncSession = Depends(get_db_session),
    current_user=Depends(get_current_user),
):
    """
    Makaleyi güncelle ve geçmişe kaydet.
    
    Özellikler:
    - Başlık, içerik, alt başlık ve kapak resmi güncellenebilir
    - Her güncelleme önceki durumu geçmişe kaydeder (max 10 versiyon)
    - Düzenleme tarihi otomatik olarak güncellenir
    """
    try:
        service = ArticleService(db)
        article = await service.update(article_id, current_user.id, body, change_summary)
        await db.commit()
        return article
    except NotFoundException as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ForbiddenException as e:
        raise HTTPException(status_code=403, detail=str(e))


@router.delete("/{article_id}", response_model=ArticleDeleteResponse)
async def delete_article(
    article_id: str,
    permanent: bool = False,
    db: AsyncSession = Depends(get_db_session),
    current_user=Depends(get_current_user),
):
    """
    Makaleyi sil (soft delete - geri alınabilir).
    
    Parameters:
    - permanent: True ise kalıcı olarak silinir (geri alınamaz)
    
    Varsayılan davranış soft delete'dir:
    - Makale görünmez olur ama veritabanında tutulur
    - Geçmişi korunur
    - İstenirse restore_deleted endpoint ile geri alınabilir
    """
    try:
        service = ArticleService(db)
        
        if permanent:
            await service.permanently_delete(article_id, current_user.id)
            message = "Makale kalıcı olarak silindi"
        else:
            await service.delete(article_id, current_user.id)
            message = "Makale silindi (restore_deleted ile geri alınabilir)"
        
        await db.commit()
        
        from datetime import datetime, timezone
        return ArticleDeleteResponse(
            success=True,
            message=message,
            article_id=article_id,
            deleted_at=datetime.now(timezone.utc),
        )
    except NotFoundException as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ForbiddenException as e:
        raise HTTPException(status_code=403, detail=str(e))


@router.post("/{article_id}/restore", response_model=ArticleRead)
async def restore_deleted_article(
    article_id: str,
    db: AsyncSession = Depends(get_db_session),
    current_user=Depends(get_current_user),
):
    """
    Soft-deleted makaleyi geri yükle.
    
    Yalnızca soft-deleted (silinmiş ama kalıcı değil) makaleler geri alınabilir.
    """
    try:
        service = ArticleService(db)
        article = await service.restore_deleted(article_id, current_user.id)
        await db.commit()
        return article
    except NotFoundException as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ForbiddenException as e:
        raise HTTPException(status_code=403, detail=str(e))


@router.get("/{article_id}/history", response_model=ResponseEnvelope[list[ArticleHistoryRead]])
async def get_article_history(
    article_id: str,
    limit: int = 10,
    db: AsyncSession = Depends(get_db_session),
    current_user=Depends(get_current_user),
):
    """
    Makale için düzenleme geçmişini döndür (son 10 versiyon).
    
    Yanıt:
    - version: 1 en eski, 10 en yenisi
    - change_summary: Ne değiştiği açıklaması
    - created_at: Değişiklik tarihi
    """
    try:
        service = ArticleService(db)
        history = await service.get_edit_history(article_id, limit=limit)
        
        if not history:
            # Article'ın kendisini kontrol et
            article = await service.get_by_id(article_id)
            if not article:
                raise HTTPException(status_code=404, detail="Makale bulunamadı")
        
        return ResponseEnvelope(
            success=True,
            data=[
                ArticleHistoryRead.from_orm(h)
                for h in history
            ],
        )
    except NotFoundException as e:
        raise HTTPException(status_code=404, detail=str(e))


@router.put("/{article_id}/history/{version}", response_model=ArticleRead)
async def restore_article_version(
    article_id: str,
    version: int,
    db: AsyncSession = Depends(get_db_session),
    current_user=Depends(get_current_user),
):
    """
    Makaleyi belirli bir versiyona geri yükle.
    
    - Mevcut durum geçmişe kaydedilir
    - İstenen versiyon geri yüklenir
    - updated_at otomatik olarak güncellenir
    """
    try:
        service = ArticleService(db)
        article = await service.restore_version(article_id, current_user.id, version)
        await db.commit()
        return article
    except NotFoundException as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ForbiddenException as e:
        raise HTTPException(status_code=403, detail=str(e))
