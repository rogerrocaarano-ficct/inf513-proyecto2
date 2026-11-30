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
# Los chunks dinámicos y las fuentes deben apuntar al prefijo público, no a '/'.
if [[ -z "${VITE_BASE:-}" && -f .env ]]; then
    VITE_BASE="$(grep -m1 '^VITE_BASE=' .env | cut -d= -f2- || true)"
fi
export VITE_BASE="${VITE_BASE:-/inf513/grupo03sc/proyecto2/build/}"
npm run build

echo "Listo: public/build actualizado."
