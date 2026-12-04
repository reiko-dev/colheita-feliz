#!/usr/bin/env bash
# Roda os testes de servidor num Postgres comum (16 ou mais novo).
#
#   supabase/tests/rodar.sh
#
# TESTE_DB_URL aponta para um banco de administração de um servidor
# descartável (padrão: postgresql://postgres@localhost:5432/postgres). O
# script recria o banco `colheita_teste`, aplica as migrações na ordem e roda
# cada arquivo de supabase/tests/*.sql. Sai com 1 se alguma verificação falhar.
set -euo pipefail
cd "$(dirname "$0")/../.."

ADMIN=${TESTE_DB_URL:-postgresql://postgres@localhost:5432/postgres}
BANCO="${ADMIN%/*}/colheita_teste"
rodar() { psql -X -q -v ON_ERROR_STOP=1 "$BANCO" "$@"; }

psql -X -q -v ON_ERROR_STOP=1 "$ADMIN" \
	-c 'drop database if exists colheita_teste' \
	-c "create database colheita_teste encoding 'UTF8' template template0"

rodar -f supabase/tests/apoio/supabase_falso.sql
for migracao in supabase/migrations/*.sql; do
	rodar -f "$migracao"
done
# Os testes conferem regras com números fixos: a configuração deles é
# congelada, para o balanceamento de data/ não quebrar teste de regra.
rodar -f supabase/tests/apoio/config_dos_testes.sql
rodar -f supabase/tests/apoio/ferramentas.sql

for teste in supabase/tests/*.sql; do
	echo "== ${teste}"
	rodar -f "$teste"
done

total=$(rodar -At -c 'select count(*) from teste.resultados')
falhas=$(rodar -At -c 'select count(*) from teste.resultados where not passou')
echo "${total} verificações, ${falhas} falhas"
if [ "$falhas" != "0" ]; then
	rodar -At -c "select 'FALHOU: ' || descricao from teste.resultados where not passou order by id"
	exit 1
fi
