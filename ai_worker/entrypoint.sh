#!/bin/sh
set -e

# Sobe o servidor do Ollama em segundo plano e aguarda ele responder antes
# de iniciar o worker — sem isso, a primeira requisição de geração de ata
# chegaria antes do Ollama estar pronto.
ollama serve &

i=0
until curl -s http://localhost:11434 >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 30 ]; then
    echo "Ollama não respondeu a tempo" >&2
    exit 1
  fi
  sleep 1
done

exec uvicorn main:app --host 0.0.0.0 --port "${PORT:-7860}"
