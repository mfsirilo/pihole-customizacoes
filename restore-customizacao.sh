#!/bin/bash
# Restaura customizações do Pi-hole após pihole -up

ADMIN=/var/www/html/admin
BACKUP=/root

set -e

echo "Verificando patch..."
if ! git -C "$ADMIN" apply --check "$BACKUP/minha-customizacao.patch" 2>/dev/null; then
    echo "ERRO: O patch tem conflitos com a versão atual do Pi-hole."
    echo "Verifique manualmente antes de continuar."
    exit 1
fi

echo "Aplicando patch..."
git -C "$ADMIN" apply "$BACKUP/minha-customizacao.patch"

echo "Copiando arquivos novos..."
cp "$BACKUP/api_schedules.lp"    "$ADMIN/api_schedules.lp"
cp "$BACKUP/groups-schedules.lp" "$ADMIN/groups-schedules.lp"
cp "$BACKUP/schedules_backend.lp" "$ADMIN/schedules_backend.lp"
cp "$BACKUP/groups-schedules.js" "$ADMIN/scripts/js/groups-schedules.js"
cp "$BACKUP/vpn.js"              "$ADMIN/scripts/js/vpn.js"
cp "$BACKUP/vpn.lp"              "$ADMIN/vpn.lp"

echo "Pronto! Customizações restauradas."
