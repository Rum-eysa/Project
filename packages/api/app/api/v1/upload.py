import uuid
from fastapi import APIRouter, UploadFile, File, HTTPException, Request, Response
from sqlalchemy import select
from app.api.dependencies import DBSession
from app.models.media import Media
from app.schemas.base import ResponseEnvelope, ok

router = APIRouter()

@router.post(
    "",
    summary="Görsel yükle (Veri tabanına kaydeder)",
)
async def upload_image(
    request: Request,
    db: DBSession,
    file: UploadFile = File(...)
):
    if not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="Sadece resim dosyaları kabul edilir.")
    
    media_id = str(uuid.uuid4())
    content = await file.read()
    
    media = Media(
        id=media_id,
        filename=file.filename,
        content_type=file.content_type,
        data=content
    )
    db.add(media)
    # db.commit() dependency tarafindan otomatik yapiliyor
    
    # URL artik /api/v1/upload/{id} formatinda olacak
    url = f"{request.base_url}api/v1/upload/{media_id}"
    
    return ok({"url": url})

@router.get(
    "/{media_id}",
    summary="Görseli getir",
)
async def get_image(
    media_id: str,
    db: DBSession
):
    result = await db.execute(select(Media).where(Media.id == media_id))
    media = result.scalar_one_or_none()
    
    if not media:
        raise HTTPException(status_code=404, detail="Görsel bulunamadı.")
        
    return Response(content=media.data, media_type=media.content_type)
