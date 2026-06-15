#!/bin/bash
# Verifica se o patch de customização ainda aplica limpo após atualizações do Pi-hole

ADMIN=/var/www/html/admin
PATCH=/root/minha-customizacao.patch
STATUS_FILE=/var/lib/pihole-patch-status

if git -C "$ADMIN" apply --reverse --check "$PATCH" 2>/dev/null; then
    # Patch já está aplicado — tudo certo
    echo "OK $(date '+%Y-%m-%d %H:%M')" > "$STATUS_FILE"
elif git -C "$ADMIN" apply --check "$PATCH" 2>/dev/null; then
    # Patch ainda não foi aplicado mas aplica limpo — precisa rodar restore
    echo "OK $(date '+%Y-%m-%d %H:%M')" > "$STATUS_FILE"
else
    # Nenhum dos dois funciona — conflito real após atualização
    echo "CONFLICT $(date '+%Y-%m-%d %H:%M')" > "$STATUS_FILE"
fi
