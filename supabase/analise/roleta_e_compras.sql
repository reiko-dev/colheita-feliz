-- Consultas de roleta e compras, para colar no SQL Editor do Supabase.
-- Dependem das tabelas da Fase 3 (PR 8: public.anuncios, public.direitos,
-- public.gemas_movimentos). Quando a Fase 3 estiver no main, viram views do
-- esquema `analise` numa migração.
--
-- O servidor é a fonte da verdade aqui (o prêmio e a compra só existem se o
-- servidor confirmou), então não dependem do analytics do cliente.

-- Roleta por dia: pedidos, confirmados (anúncio assistido), entregues e
-- jogadores distintos. "pedidos - confirmados" = quem desistiu do anúncio.
select dia,
	count(*) as pedidos,
	count(confirmado_em) as confirmados,
	count(entregue_em) as entregues,
	count(distinct jogador_id) as jogadores,
	round(100.0 * count(confirmado_em) / nullif(count(*), 0), 1) as pct_assistiu
from public.anuncios
where ponto = 'roleta'
group by dia order by dia desc limit 30;

-- Giros por jogador no dia (quem bate o limite todo dia).
select dia, giros, count(*) as jogadores
from (select dia, jogador_id, count(*) filter (where entregue_em is not null) as giros
	from public.anuncios where ponto = 'roleta' group by dia, jogador_id) t
group by dia, giros order by dia desc, giros;

-- Compras por dia, canal e produto (sem o modo simulado).
select date_trunc('day', criado_em)::date as dia, canal, tipo, produto,
	count(*) as compras, count(distinct jogador_id) as compradores,
	count(*) filter (where estado = 'reembolsado') as reembolsos
from public.direitos
where canal <> 'simulado'
group by 1, 2, 3, 4 order by 1 desc, compras desc;

-- Conversão: jogadores que já pagaram alguma vez / jogadores ativos nos últimos 30 dias.
select
	(select count(distinct jogador_id) from public.direitos where canal <> 'simulado' and estado <> 'reembolsado') as pagantes,
	(select count(*) from public.jogadores where ultima_atividade > now() - interval '30 days') as ativos_30d;

-- Gemas: de onde vêm e para onde vão, por dia.
select date_trunc('day', em)::date as dia, origem,
	sum(quantidade) filter (where quantidade > 0) as entrou,
	-sum(quantidade) filter (where quantidade < 0) as saiu
from public.gemas_movimentos
group by 1, 2 order by 1 desc, 2;
