#!/usr/bin/env bash
# Instala la aplicación en el servidor: dependencias, base de datos desde cero,
# datos iniciales y assets compilados. El código ya debe estar clonado.
#
# Uso: bash setup.sh [--yes]
#   --yes  omite la confirmación del borrado de la base de datos.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

ASK_CONFIRMATION=1
for argument in "$@"; do
    case "$argument" in
        -y|--yes) ASK_CONFIRMATION=0 ;;
        *)
            echo "ERROR: opción desconocida '$argument'. Uso: bash setup.sh [--yes]" >&2
            exit 1
            ;;
    esac
done

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "ERROR: se requiere '$1' en el PATH." >&2
        exit 1
    fi
}

require_command php
require_command composer
require_command node
require_command npm

if [[ ! -f .env ]]; then
    cp .env.production.example .env
    echo "Se creó .env desde .env.production.example."
fi

# Se genera antes de composer install para que artisan no sea necesario todavía.
if ! grep -q '^APP_KEY=base64:' .env; then
    generated_key="$(php -r "echo 'base64:'.base64_encode(random_bytes(32));")"
    sed -i "s|^APP_KEY=.*|APP_KEY=${generated_key}|" .env
    echo "Se generó APP_KEY."
fi

# Los valores pendientes se rechazan para no migrar con credenciales de ejemplo.
if grep -q 'CAMBIAR_' .env; then
    echo >&2
    echo "ERROR: edita .env y completa los valores pendientes antes de continuar:" >&2
    grep -n 'CAMBIAR_' .env >&2
    echo >&2
    echo "Marcadores: esquema, usuario y password de PostgreSQL, y email/password del administrador." >&2
    exit 1
fi

echo "ADVERTENCIA: migrate:fresh elimina todas las tablas y sus datos actuales."
if [[ "$ASK_CONFIRMATION" -eq 1 ]]; then
    read -r -p "¿Continuar? [s/N] " answer
    if [[ ! "$answer" =~ ^[sS]$ ]]; then
        echo "Cancelado."
        exit 0
    fi
fi

echo "==> Instalando dependencias PHP..."
composer install --no-dev --prefer-dist --optimize-autoloader --no-interaction

# optimize:clear también vacía la caché de datos y falla si la tabla "cache"
# todavía no existe, así que solo se limpian las cachés de archivo.
echo "==> Limpiando cachés de configuración, rutas y vistas..."
php artisan config:clear
php artisan route:clear
php artisan view:clear

# AppServiceProvider prohíbe comandos destructivos en producción; el override
# temporal permite este único migrate:fresh sin debilitar la configuración final.
echo "==> Reiniciando la base de datos..."
APP_ENV=local php artisan migrate:fresh --force

echo "==> Sembrando roles, permisos y administrador..."
php artisan db:seed --force

echo "==> Compilando el frontend..."
bash "$SCRIPT_DIR/compile.sh"

echo "==> Accesos directos a los assets desde la raíz del sitio..."
# El servidor publica el proyecto bajo un prefijo, pero Vite y los favicons
# pueden pedir /build/... y /favicon.*; estos enlaces los resuelven sin tocar
# la configuración de Apache.
for asset_link in build favicon.ico favicon.svg apple-touch-icon.png; do
    if [[ ! -e "$asset_link" ]]; then
        ln -s "public/$asset_link" "$asset_link"
    fi
done

echo "==> Enlace público de almacenamiento..."
if ! php artisan storage:link --force; then
    echo "AVISO: no se pudo crear public/storage; revisa permisos o soporte de symlinks." >&2
fi

echo "==> Permisos de escritura..."
# El servidor ejecuta PHP-FPM como apache/www-data, no como el usuario que clonó
# el proyecto. Hay que darle escritura explícita; si hay ACLs se usa el usuario
# web detectado y, si no, se habilita la escritura para todos.
mkdir -p storage/framework/views storage/framework/cache/data storage/logs bootstrap/cache
WEB_USER="${WEB_USER:-}"
if [[ -z "$WEB_USER" ]]; then
    for candidate in apache www-data www; do
        if id "$candidate" >/dev/null 2>&1; then
            WEB_USER="$candidate"
            break
        fi
    done
fi

if [[ -n "$WEB_USER" ]] && command -v setfacl >/dev/null 2>&1 \
    && setfacl -R -m "u:${WEB_USER}:rwx" storage bootstrap/cache \
    && find storage bootstrap/cache -type d -exec setfacl -m "d:u:${WEB_USER}:rwx" {} +; then
    chmod -R ug+rwX storage bootstrap/cache
else
    if ! chmod -R 777 storage bootstrap/cache; then
        echo "AVISO: no se pudieron ajustar los permisos; revísalos manualmente." >&2
    fi
fi

echo "==> Cacheando configuración, rutas y vistas..."
php artisan optimize

echo
echo "Listo: base de datos, datos iniciales y assets preparados."
echo "Si cambias .env más adelante, ejecuta: php artisan optimize:clear && php artisan optimize"
