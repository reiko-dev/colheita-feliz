#!/usr/bin/env bash
# Confere um dump do Supabase antes de criptografar: os três arquivos existem,
# o esquema tem as tabelas do jogo e os dados têm o COPY de cada uma.
# Uso: tools/conferir_backup.sh <pasta com roles.sql, schema.sql e data.sql>
set -euo pipefail
pasta=${1:?pasta do dump}
falhou=0
for arquivo in roles.sql schema.sql data.sql; do
	if [ ! -s "$pasta/$arquivo" ]; then
		echo "FALTA: $arquivo vazio ou ausente"; falhou=1
	fi
done
for tabela in jogadores fazendas casas operacoes; do
	grep -q "CREATE TABLE IF NOT EXISTS \"public\".\"$tabela\"\|CREATE TABLE \"public\".\"$tabela\"\|CREATE TABLE public.$tabela" "$pasta/schema.sql" \
		|| { echo "FALTA no esquema: public.$tabela"; falhou=1; }
	grep -q "COPY \"public\".\"$tabela\"\|COPY public.$tabela" "$pasta/data.sql" \
		|| { echo "FALTA nos dados: public.$tabela"; falhou=1; }
done
# As contas (auth.users) ficam no mesmo arquivo; sem elas o jogador perde o login.
grep -q 'COPY "auth"."users"\|COPY auth.users' "$pasta/data.sql" \
	|| echo "AVISO: auth.users não apareceu no data.sql; confira antes de depender deste backup."
if [ "$falhou" = 1 ]; then
	exit 1
fi
echo "Dump conferido: $(du -sh "$pasta" | cut -f1), $(grep -c '^COPY ' "$pasta/data.sql") tabelas com dados."
