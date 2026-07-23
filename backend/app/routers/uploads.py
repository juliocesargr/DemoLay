from fastapi import APIRouter, Depends, File, UploadFile

from app.api_deps import get_current_user
from app.core.storage import upload_image
from app.db.models import Usuario

router = APIRouter()


@router.post("/image")
async def upload_post_image(
    file: UploadFile = File(...),
    current_user: Usuario = Depends(get_current_user),
):
    """Recebe uma foto (ex.: tirada pela câmera ao compor uma publicação)
    e devolve a URL pública permanente para usar em `imagem_url`."""
    content = await file.read()
    url = await upload_image(content, file.content_type or "", folder="posts")
    return {"url": url}
