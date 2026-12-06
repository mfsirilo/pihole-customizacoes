#!/bin/bash
# Restaura customizações do Pi-hole após pihole -up

ADMIN=/var/www/html/admin
BACKUP=/root
PATCH="$BACKUP/minha-customizacao.patch"

set -e

echo "Verificando patch..."
if git -C "$ADMIN" apply --check "$PATCH" 2>/dev/null; then
    echo "Aplicando patch..."
    git -C "$ADMIN" apply "$PATCH"
else
    # O Pi-hole mudou trechos próximos às customizações. A mesclagem em 3 vias
    # usa a versão original dos arquivos (pelo hash no patch) para encaixar as
    # mudanças. Busca as tags do upstream para garantir que essa versão exista.
    echo "Aplicação simples falhou. Tentando mesclagem em 3 vias..."
    git -C "$ADMIN" fetch --tags -q origin 2>/dev/null || true
    FILES=$(grep '^+++ b/' "$PATCH" | sed 's|^+++ b/||')

    if git -C "$ADMIN" apply --3way "$PATCH" \
        && ! git -C "$ADMIN" grep -q -e '^<<<<<<< ' -e '^>>>>>>> ' -- $FILES; then
        # --3way deixa as mudanças no index; mantém só na árvore de trabalho
        git -C "$ADMIN" reset -q
        echo "Mesclagem em 3 vias aplicada sem conflitos."
        echo "Revise com: git -C $ADMIN diff"
        echo "Se estiver tudo certo, atualize o patch salvo:"
        echo "  git -C $ADMIN diff > $PATCH"
    else
        # Desfaz qualquer mesclagem parcial, deixando os arquivos como o upstream
        git -C "$ADMIN" reset -q
        git -C "$ADMIN" checkout -- $FILES
        echo "ERRO: O patch tem conflitos com a versão atual do Pi-hole."
        echo "Nada foi alterado. Verifique manualmente antes de continuar."
        exit 1
    fi
fi

echo "Copiando arquivos novos..."
cp "$BACKUP/api_schedules.lp"    "$ADMIN/api_schedules.lp"
cp "$BACKUP/groups-schedules.lp" "$ADMIN/groups-schedules.lp"
cp "$BACKUP/schedules_backend.lp" "$ADMIN/schedules_backend.lp"
cp "$BACKUP/groups-schedules.js" "$ADMIN/scripts/js/groups-schedules.js"
cp "$BACKUP/vpn.js"              "$ADMIN/scripts/js/vpn.js"
cp "$BACKUP/vpn.lp"              "$ADMIN/vpn.lp"
cp "$BACKUP/panic.js"            "$ADMIN/scripts/js/panic.js"
cp "$BACKUP/panic.lp"            "$ADMIN/panic.lp"

echo "Pronto! Customizações restauradas."
