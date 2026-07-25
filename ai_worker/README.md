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

- **Oracle Cloud Always Free** (recomendado): VM ARM Ampere com 4 vCPU + 24 GB
  RAM, gratuita para sempre. Instale Ollama + este worker, abra a porta 8080 no
  firewall/Security List e aponte `AI_WORKER_URL` para o IP público. Roda
  `gemma3:4b` + Whisper `small`/`medium` com folga e fica persistente.
- **Hugging Face Spaces** (CPU grátis, 16 GB): rode como um Space Docker
  expondo a porta. Hiberna após inatividade e é mais lento, mas funciona.
- **Seu PC**: para desenvolvimento/demonstração, rode localmente e exponha com
  um túnel (ex.: `cloudflared tunnel --url http://localhost:8080`) se precisar
  que o backend online alcance sua máquina.

## Desempenho

- CPU: Whisper `small` transcreve ~1 min de áudio em ~10–30 s; o Gemma 3 `4b`
  leva de alguns segundos a alguns minutos por ata, dependendo da máquina.
- GPU: defina `WHISPER_DEVICE=cuda` e `WHISPER_COMPUTE=float16` para acelerar
  bastante a transcrição.
