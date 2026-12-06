# Pi-hole Customizações

Arquivos de customização do Pi-hole para restauração após `pihole -up`.

## Arquivos modificados (via patch)

- `queries.lp` — filtros de consulta customizados
- `scripts/js/groups-domains.js`
- `scripts/js/queries.js`
- `scripts/js/utils.js`
- `scripts/lua/sidebar.lp`

## Arquivos novos

- `api_schedules.lp` + `schedules_backend.lp` + `groups-schedules.lp` — agendamentos de grupos
- `groups-schedules.js` — frontend dos agendamentos
- `vpn.lp` + `vpn.js` — painel VPN
- `panic.lp` + `panic.js` + `pihole-panic` — Modo Pânico (bloqueio global com whitelist emergencial)

## Como restaurar após `pihole -up`

```bash
bash /root/restore-customizacao.sh
```

## Atualizar o patch após novas modificações

```bash
git -C /var/www/html/admin diff > /root/pihole-customizacoes/minha-customizacao.patch
cp /var/www/html/admin/api_schedules.lp /root/pihole-customizacoes/
cp /var/www/html/admin/scripts/js/vpn.js /root/pihole-customizacoes/
cp /var/www/html/admin/panic.lp /root/pihole-customizacoes/
cp /var/www/html/admin/scripts/js/panic.js /root/pihole-customizacoes/
# etc.
git -C /root/pihole-customizacoes add -A && git -C /root/pihole-customizacoes commit -m "atualiza customizações"
git -C /root/pihole-customizacoes push
```
