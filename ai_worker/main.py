"""AI worker do Assistente Inteligente de Atas — Conecta DeMolay.

Serviço à parte (open source, gratuito) que faz o trabalho pesado de IA
para o backend: recebe a URL de um áudio, transcreve com Faster-Whisper e
gera os artefatos da ata com o Ollama (Gemma 3). O backend do Conecta
DeMolay chama o endpoint POST /process deste serviço.

Roda em qualquer máquina com CPU/RAM suficientes (ex.: Oracle Cloud Always
Free, um PC, etc.) com o Ollama instalado ao lado. Veja o README.md.

Variáveis de ambiente (todas opcionais):
  AI_WORKER_TOKEN   - se definido, exige "Authorization: Bearer <token>"
  OLLAMA_URL        - default http://localhost:11434
  OLLAMA_MODEL      - default gemma3:4b (pode vir no corpo da requisição)
  WHISPER_MODEL     - default small   (pode vir no corpo da requisição)
  WHISPER_DEVICE    - default cpu      (use "cuda" se tiver GPU)
  WHISPER_COMPUTE   - default int8     (use "float16" em GPU)
"""
import json
import os
import tempfile

import httpx
from fastapi import FastAPI, Header, HTTPException
from faster_whisper import WhisperModel
from pydantic import BaseModel

AI_WORKER_TOKEN = os.getenv("AI_WORKER_TOKEN", "")
OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434").rstrip("/")
DEFAULT_OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "gemma3:4b")
DEFAULT_WHISPER_MODEL = os.getenv("WHISPER_MODEL", "small")
WHISPER_DEVICE = os.getenv("WHISPER_DEVICE", "cpu")
WHISPER_COMPUTE = os.getenv("WHISPER_COMPUTE", "int8")

# Limite de caracteres da transcrição enviada ao LLM, para não estourar o
# contexto em reuniões muito longas.
MAX_TRANSCRICAO_CHARS = 24000

app = FastAPI(title="Conecta DeMolay - AI Worker de Atas")

# Cache do modelo Whisper por tamanho (carregar é lento; reusa entre chamadas).
_whisper_cache: dict[str, WhisperModel] = {}


def _get_whisper(model_size: str) -> WhisperModel:
    if model_size not in _whisper_cache:
        _whisper_cache[model_size] = WhisperModel(
            model_size, device=WHISPER_DEVICE, compute_type=WHISPER_COMPUTE
        )
    return _whisper_cache[model_size]


class ProcessIn(BaseModel):
    audio_url: str
    ollama_model: str | None = None
    whisper_model: str | None = None


PROMPT_SISTEMA = (
    "Você é um secretário de atas experiente. A partir da transcrição de uma "
    "reunião, você redige documentos claros e objetivos em português do Brasil. "
    "Responda SEMPRE somente com um objeto JSON válido, sem nenhum texto fora dele."
)

PROMPT_USUARIO = """A seguir está a transcrição de uma reunião. Gere um objeto JSON com EXATAMENTE estas chaves (todas com valor em texto, usando listas com "- " quando fizer sentido):

- "ata": a ata formal e completa da reunião, em parágrafos, cobrindo o que foi discutido.
- "resumo_executivo": um resumo curto (3 a 6 linhas) dos pontos principais.
- "decisoes": as decisões tomadas, uma por linha começando com "- ".
- "pendencias": assuntos que ficaram em aberto/pendentes, uma por linha com "- ".
- "tarefas": as tarefas atribuídas com o responsável e prazo quando houver, no formato "- [Responsável] Tarefa (prazo)".
- "proximos_eventos": eventos, reuniões ou datas mencionadas para o futuro, uma por linha com "- ".

Se alguma seção não tiver conteúdo na transcrição, use uma string vazia "". Não invente informações que não estejam na transcrição.

Transcrição:
\"\"\"
{transcricao}
\"\"\"
"""

CHAVES = ("ata", "resumo_executivo", "decisoes", "pendencias", "tarefas", "proximos_eventos")


def _conferir_token(authorization: str | None) -> None:
    if not AI_WORKER_TOKEN:
        return
    esperado = f"Bearer {AI_WORKER_TOKEN}"
    if authorization != esperado:
        raise HTTPException(status_code=401, detail="Token inválido")


async def _baixar_audio(url: str) -> str:
    async with httpx.AsyncClient(timeout=120.0) as client:
        resp = await client.get(url)
    if resp.status_code != 200:
        raise HTTPException(status_code=400, detail=f"Não foi possível baixar o áudio ({resp.status_code})")
    sufixo = os.path.splitext(url.split("?")[0])[1] or ".webm"
    fd, caminho = tempfile.mkstemp(suffix=sufixo)
    with os.fdopen(fd, "wb") as f:
        f.write(resp.content)
    return caminho


def _transcrever(caminho: str, model_size: str) -> str:
    modelo = _get_whisper(model_size)
    segments, _info = modelo.transcribe(caminho, language="pt", vad_filter=True)
    return " ".join(seg.text.strip() for seg in segments).strip()


async def _gerar_artefatos(transcricao: str, ollama_model: str) -> dict:
    prompt = PROMPT_USUARIO.format(transcricao=transcricao[:MAX_TRANSCRICAO_CHARS])
    body = {
        "model": ollama_model,
        "messages": [
            {"role": "system", "content": PROMPT_SISTEMA},
            {"role": "user", "content": prompt},
        ],
        "stream": False,
        "format": "json",
        "options": {"temperature": 0.2},
    }
    async with httpx.AsyncClient(timeout=60 * 25) as client:
        resp = await client.post(f"{OLLAMA_URL}/api/chat", json=body)
    if resp.status_code != 200:
        raise HTTPException(status_code=502, detail=f"Ollama retornou erro: {resp.text[:500]}")

    conteudo = resp.json().get("message", {}).get("content", "{}")
    try:
        dados = json.loads(conteudo)
    except json.JSONDecodeError:
        # Se o modelo devolver algo fora do JSON, joga tudo na ata para não perder.
        dados = {"ata": conteudo}
    return {chave: str(dados.get(chave) or "") for chave in CHAVES}


@app.get("/health")
def health():
    return {"ok": True, "ollama_url": OLLAMA_URL, "default_model": DEFAULT_OLLAMA_MODEL}


@app.post("/process")
async def process(payload: ProcessIn, authorization: str | None = Header(default=None)):
    _conferir_token(authorization)

    caminho = await _baixar_audio(payload.audio_url)
    try:
        transcricao = _transcrever(caminho, payload.whisper_model or DEFAULT_WHISPER_MODEL)
    finally:
        try:
            os.remove(caminho)
        except OSError:
            pass

    if not transcricao:
        raise HTTPException(status_code=422, detail="A transcrição ficou vazia (áudio sem fala reconhecível)")

    artefatos = await _gerar_artefatos(transcricao, payload.ollama_model or DEFAULT_OLLAMA_MODEL)
    return {"transcricao": transcricao, **artefatos}
