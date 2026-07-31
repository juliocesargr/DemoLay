"""Cliente do Assistente Inteligente de Atas.

Faster-Whisper (transcrição) e a API da Groq (geração dos artefatos) rodam
num serviço à parte — o "AI worker" (ver a pasta `ai_worker/` na raiz do
projeto). Este módulo só faz a chamada HTTP para esse worker; assim o
backend continua leve e o worker pode rodar onde houver recurso (um
segundo Web Service no Render, Oracle Cloud Always Free, um PC local,
etc.), bastando apontar `AI_WORKER_URL`.
"""
import asyncio

import httpx
from fastapi import HTTPException, status

from app.core.config import settings

# Transcrever + gerar 7 documentos numa reunião longa pode levar vários
# minutos, ainda mais em CPU — por isso o timeout é generoso.
TIMEOUT_SEGUNDOS = 60 * 30

# 502/503/504 na primeira tentativa geralmente é o worker "dormindo" (plano
# gratuito do Render hiberna após inatividade e demora uns 30-50s para
# acordar) — vale tentar de novo automaticamente antes de desistir.
STATUS_TRANSITORIOS = (502, 503, 504)
MAX_TENTATIVAS = 3
ESPERA_ENTRE_TENTATIVAS_SEGUNDOS = 20

CAMPOS_ARTEFATOS = (
    "transcricao",
    "ata",
    "resumo_executivo",
    "decisoes",
    "pendencias",
    "tarefas",
    "proximos_eventos",
)


async def processar_audio(audio_url: str) -> dict:
    """Envia a URL do áudio ao AI worker e devolve os artefatos gerados.

    Lança HTTPException se a IA não estiver configurada ou se o worker
    falhar/estiver fora do ar — o chamador registra isso no status da ata."""
    if not settings.ai_configured:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="O Assistente de Atas (IA) não está configurado no servidor",
        )

    headers = {}
    if settings.ai_worker_token:
        headers["Authorization"] = f"Bearer {settings.ai_worker_token}"

    payload = {
        "audio_url": audio_url,
        "groq_model": settings.groq_model,
        "whisper_model": settings.whisper_model,
    }

    url = settings.ai_worker_url.rstrip("/") + "/process"

    response: httpx.Response | None = None
    erro_conexao: str | None = None
    for tentativa in range(MAX_TENTATIVAS):
        erro_conexao = None
        try:
            async with httpx.AsyncClient(timeout=TIMEOUT_SEGUNDOS) as client:
                response = await client.post(url, json=payload, headers=headers)
        except httpx.HTTPError as e:
            erro_conexao = str(e)
            response = None

        transitorio = response is not None and response.status_code in STATUS_TRANSITORIOS
        if response is not None and response.status_code == 200:
            break
        if not transitorio and erro_conexao is None:
            # Erro definitivo (ex.: 400/422 do próprio worker) — não adianta tentar de novo.
            break
        if tentativa < MAX_TENTATIVAS - 1:
            await asyncio.sleep(ESPERA_ENTRE_TENTATIVAS_SEGUNDOS)

    if erro_conexao is not None:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Não foi possível contatar o serviço de IA: {erro_conexao}",
        )
    if response is None or response.status_code != 200:
        detalhe = response.text[:500] if response is not None else "sem resposta"
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"O serviço de IA retornou erro: {detalhe}",
        )

    dados = response.json()
    # Normaliza: garante que todos os campos existam (o worker pode omitir
    # algum se o modelo não gerar aquela seção).
    return {campo: (dados.get(campo) or "") for campo in CAMPOS_ARTEFATOS}
