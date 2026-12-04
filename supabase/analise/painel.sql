-- O painel do dia, para colar no SQL Editor do Supabase (produção).
-- As views ficam no esquema `analise` (migração 20261204020001_operacao).

-- Funil da primeira sessão dos últimos 14 dias.
select * from analise.funil_primeira_sessao where dia > current_date - 14 order by dia desc;

-- Retenção D1 / D7 / D30 por coorte, em porcentagem.
select coorte, jogadores,
	round(100.0 * d1 / nullif(jogadores, 0), 1) as d1_pct,
	round(100.0 * d7 / nullif(jogadores, 0), 1) as d7_pct,
	round(100.0 * d30 / nullif(jogadores, 0), 1) as d30_pct
from analise.retencao order by coorte desc limit 30;

-- Jogadores ativos por dia.
select * from analise.ativos_por_dia order by dia desc limit 30;

-- Erros do cliente de hoje e de ontem, os mais frequentes primeiro.
select * from analise.erros_por_dia where dia >= current_date - 1 order by vezes desc limit 50;

-- Versões em uso (pelo início de sessão) nos últimos 7 dias.
select versao, plataforma, count(distinct jogador_id) as jogadores
from operacao.eventos where nome = 'sessao_inicio' and em > now() - interval '7 days'
group by 1, 2 order by 3 desc;

-- Resumo das últimas 24 h (o mesmo que o monitor lê).
select public.resumo_da_operacao(24);
