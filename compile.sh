#!/usr/bin/env bash
# Compila únicamente los assets del frontend; no toca la base de datos ni .env.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

for command_name in node npm; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        echo "ERROR: se requiere '$command_name' en el PATH." >&2
        exit 1
    fi
done

echo "==> Instalando dependencias de Node..."
npm ci --no-audit --no-fund

echo "==> Compilando assets..."
npm run build

echo "Listo: public/build actualizado."
