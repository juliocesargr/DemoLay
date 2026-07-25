---
title: Conecta DeMolay AI Worker
emoji: 🎙️
colorFrom: blue
colorTo: green
sdk: docker
app_port: 7860
pinned: false
---

# AI Worker — Assistente Inteligente de Atas

Serviço open source que faz a parte de IA do módulo de Atas do Conecta DeMolay:
transcreve o áudio da reunião com **Faster-Whisper** e gera os artefatos da ata
(ata, resumo executivo, decisões, pendências, tarefas, próximos eventos) com o
**Ollama** rodando **Gemma 3**.

O backend do Conecta DeMolay chama o endpoint `POST /process` deste serviço.
Ele **não** roda no plano gratuito do Render (precisa de vários GB de RAM), por
isso é um serviço separado. Aponte o backend para ele com a variável
`AI_WORKER_URL`.

## O que ele expõe

- `GET /health` — status.
- `POST /process` — corpo `{"audio_url": "...", "ollama_model": "gemma3:4b", "whisper_model": "small"}`.
  Retorna `{transcricao, ata, resumo_executivo, decisoes, pendencias, tarefas, proximos_eventos}`.
  Se `AI_WORKER_TOKEN` estiver definido, exige o header `Authorization: Bearer <token>`.

## Pré-requisitos

1. **Ollama** instalado e rodando: https://ollama.com/download
2. Baixar o modelo:
   ```bash
   ollama pull gemma3:4b
   ```
3. Python 3.10+ e as dependências:
   ```bash
   pip install -r requirements.txt
   ```
   > No primeiro uso, o Faster-Whisper baixa o modelo de transcrição (`small` ≈ 500 MB) automaticamente.

## Rodar

```bash
# opcional: proteger o serviço com um token
export AI_WORKER_TOKEN="um-segredo-forte"
uvicorn main:app --host 0.0.0.0 --port 8080
```

Teste:
```bash
curl http://localhost:8080/health
```

## Ligar ao backend

No backend (Render, ou local), defina as variáveis de ambiente:

| Variável | Valor |
|---|---|
| `AI_WORKER_URL` | `http://SEU_HOST:8080` |
| `AI_WORKER_TOKEN` | o mesmo `AI_WORKER_TOKEN` do worker (se usou) |
| `OLLAMA_MODEL` | `gemma3:4b` (opcional) |
| `WHISPER_MODEL` | `small` (opcional) |

Sem `AI_WORKER_URL`, o módulo de Atas por IA fica desabilitado (retorna 503),
sem afetar o resto do app.

## Onde hospedar de graça (online)

### Hugging Face Spaces (usado neste projeto)

Este diretório já vem pronto para virar um **Space Docker**: `Dockerfile` +
`entrypoint.sh` sobem o Ollama, baixam o Gemma 3 e o Faster-Whisper **durante
o build** (para não rebaixar ~4 GB a cada reinício) e o próprio `README.md`
tem o cabeçalho YAML que o Hugging Face exige para reconhecer o Space.

Passo a passo:

1. Crie uma conta em https://huggingface.co (se ainda não tiver).
2. **New Space** → escolha um nome (ex. `conecta-demolay-ai-worker`), **SDK:
   Docker**, hardware **CPU basic** (grátis), visibilidade **Private**
   (recomendado — o token de acesso já protege o endpoint, mas Private evita
   tráfego indesejado e listagem pública).
3. Envie os arquivos deste diretório (`Dockerfile`, `entrypoint.sh`,
   `main.py`, `requirements.txt`, `README.md`) para o repositório do Space —
   pela interface web ("Add file" / arrastar e soltar) ou via git:
   ```bash
   git clone https://huggingface.co/spaces/SEU_USUARIO/conecta-demolay-ai-worker
   cp Dockerfile entrypoint.sh main.py requirements.txt README.md conecta-demolay-ai-worker/
   cd conecta-demolay-ai-worker && git add . && git commit -m "AI worker" && git push
   ```
4. Em **Settings → Variables and secrets**, adicione um **secret**
   `AI_WORKER_TOKEN` com um valor forte (ex.: gerado com `openssl rand -hex 32`)
   — isso protege o endpoint de qualquer um que descubra a URL do Space.
5. Aguarde o build (alguns minutos — ele baixa o Ollama, o modelo Gemma 3 e o
   Faster-Whisper). Acompanhe em **Logs**.
6. Quando o status ficar "Running", a URL do worker é
   `https://SEU_USUARIO-conecta-demolay-ai-worker.hf.space` — teste com
   `curl https://.../health`.
7. No backend (Render), configure `AI_WORKER_URL` com essa URL e
   `AI_WORKER_TOKEN` com o mesmo valor do secret do passo 4.

> Spaces gratuitos hibernam após um tempo sem uso e demoram para acordar na
> primeira requisição seguinte (o container reinicia, mas os modelos já
> ficaram gravados na imagem no build — não precisa rebaixar).

### Outras opções

- **Oracle Cloud Always Free**: VM ARM Ampere com 4 vCPU + 24 GB RAM,
  gratuita para sempre e sem hibernação — mais rápida que o Spaces, mas exige
  criar conta e configurar a VM manualmente.
- **Seu PC**: para desenvolvimento/demonstração, rode localmente e exponha com
  um túnel (ex.: `cloudflared tunnel --url http://localhost:8080`) se precisar
  que o backend online alcance sua máquina.

## Desempenho

- CPU: Whisper `small` transcreve ~1 min de áudio em ~10–30 s; o Gemma 3 `4b`
  leva de alguns segundos a alguns minutos por ata, dependendo da máquina.
- GPU: defina `WHISPER_DEVICE=cuda` e `WHISPER_COMPUTE=float16` para acelerar
  bastante a transcrição.
