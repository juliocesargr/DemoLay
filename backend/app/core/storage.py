"""Upload de arquivos para o Supabase Storage.

Usado para as fotos anexadas às publicações do Rolê DeMolay. O Supabase
Storage é acessado via sua API REST diretamente (sem SDK), autenticando
com a Service Role Key — que tem permissão de escrita mesmo em buckets com
Row Level Security habilitado.
"""
import uuid

import httpx
from fastapi import HTTPException, status

from app.core.config import settings

CONTENT_TYPES_PERMITIDOS = {"image/jpeg", "image/png", "image/webp", "image/gif"}
TAMANHO_MAXIMO_BYTES = 8 * 1024 * 1024  # 8 MB


async def upload_image(content: bytes, content_type: str, *, folder: str) -> str:
    if not settings.storage_configured:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Upload de imagens não está configurado no servidor",
        )

    if content_type not in CONTENT_TYPES_PERMITIDOS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Formato de imagem não suportado. Use JPEG, PNG, WEBP ou GIF.",
        )

    if len(content) > TAMANHO_MAXIMO_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Imagem muito grande (máximo 8 MB).",
        )

    extensao = content_type.split("/")[-1]
    caminho = f"{folder}/{uuid.uuid4()}.{extensao}"
    bucket = settings.supabase_storage_bucket

    upload_url = f"{settings.supabase_url}/storage/v1/object/{bucket}/{caminho}"
    headers = {
        "Authorization": f"Bearer {settings.supabase_service_key}",
        "apikey": settings.supabase_service_key,
        "Content-Type": content_type,
    }

    try:
        async with httpx.AsyncClient(timeout=30.0) as client:
            response = await client.post(upload_url, headers=headers, content=content)
    except httpx.HTTPError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Não foi possível conectar ao armazenamento de imagens: {e}",
        )

    if response.status_code not in (200, 201):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Falha ao enviar imagem para o armazenamento: {response.text}",
        )

    return f"{settings.supabase_url}/storage/v1/object/public/{bucket}/{caminho}"
