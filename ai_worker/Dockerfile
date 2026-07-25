# Imagem do AI Worker (Assistente Inteligente de Atas) para hospedar como
# um Hugging Face Space (SDK Docker). Empacota o Ollama + o modelo Gemma 3
# e o Faster-Whisper, junto com o worker FastAPI que o backend chama.
FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Instala o Ollama (servidor + CLI).
RUN curl -fsSL https://ollama.com/install.sh | sh

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY main.py entrypoint.sh ./
RUN chmod +x entrypoint.sh

# Baixa os modelos durante o BUILD (não em runtime), para que fiquem
# gravados na imagem e o Space não precise rebaixar ~4GB toda vez que o
# container reinicia (o disco do container é efêmero no plano gratuito,
# mas o resultado do build persiste na imagem).
RUN python -c "from faster_whisper import WhisperModel; WhisperModel('small')"
RUN sh -c 'ollama serve & \
    OLLAMA_PID=$!; \
    sleep 5; \
    ollama pull gemma3:4b; \
    kill $OLLAMA_PID || true'

ENV WHISPER_MODEL=small
ENV OLLAMA_MODEL=gemma3:4b

# Hugging Face Spaces (SDK Docker) espera o app respondendo na porta 7860.
EXPOSE 7860

CMD ["./entrypoint.sh"]
