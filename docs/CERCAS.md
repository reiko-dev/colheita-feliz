# Cercas modulares

Oito cercas na Decoração da Feirinha: branca, preta, azul, verde, rosa,
madeira, concreto e pequena. Os desenhos são os aprovados pelo Vitor em
2026-12-11 (`/mnt/project-files/cercas/final/`).

## Medidas (decisão do Vitor)

| | |
|---|---|
| Peça | 2 m = 4 quadradinhos de 0,5 m (o lado inteiro de um canteiro) |
| Canteiro cercado | 4 peças |
| Postes | um a cada 0,5 m (fiel à arte), dividido no nó entre as peças |
| Altura | padrão 0,65 m · concreto 0,85 m · pequena 0,35 m |

## Onde a cerca fica

A cerca não ocupa quadradinho: fica nas **arestas** da grade de 0,5 m.

- Uma peça é guardada como `{tipo, x, y, eixo, desde}`. Ela começa no nó `(x, y)` e segue 4 arestas para +x (eixo 0) ou +y (eixo 1).
- A aresta `(x, y, 0)` separa as unidades `(x, y-1)` e `(x, y)`.
- A aresta `(x, y, 1)` separa `(x-1, y)` e `(x, y)`.
- Encaixes e postes não são guardados. Saem das posições a cada desenho (`Cercas.postes` e `Cercas.vaos`), então nunca há poste repetido e a travessa vai contínua de poste a poste.

### Regras

As mesmas regras valem no jogo (`Farm.motivo_da_cerca`) e no servidor (`privado.motivo_da_cerca`):

- nenhuma aresta repetida, nem em parte;
- pelo menos um lado de cada aresta dentro da área do jogador;
- a cerca não corta por dentro um canteiro, uma construção ou o depósito (na borda pode);
- modelos diferentes não dividem nó (`cerca_de_outro_modelo`): o encaixe é só entre peças do mesmo modelo;
- canteiro, construção e depósito não podem ser postos com uma cerca passando por dentro deles.

## Arquivos

| Arquivo | O que faz |
|---|---|
| `core/cercas.gd` | Regras puras: arestas, nós, postes, vãos, corte de retângulo |
| `core/farm.gd` | Colocar, mover, guardar, carregar e salvar; XP da compra |
| `core/operacoes.gd` | Operações `colocar_cerca`, `mover_cerca`, `guardar_cerca` |
| `core/caminho.gd` | Caminho na grade fina que respeita as cercas |
| `game/world/modelo_de_cerca.gd` | Geometria procedural das 4 formas e as cores dos 8 modelos |
| `game/world/cercas_do_terreno.gd` | Desenho com MultiMesh, uma camada por modelo e parte |
| `game/testes/teste_inicio.gd` | Pôr, compra contínua, girar, mover, excluir, prévia, colisão |
| `tools/modelos/gerar_cercas.gd` | Exporta os GLB (`assets/models/cercas/`) usados na vitrine da Feirinha |
| `supabase/migrations/20261211080000_cercas.sql` | Servidor, com o desfazer em `supabase/desfazer/cercas_desfazer.sql` |
| `tests/cena_cercas.gd`, `supabase/tests/16_cercas.sql` | Testes |
| `tests/foto_cercas.gd`, `tests/foto_cercas_todas.gd`, `tools/debug_cercas.gd` | Capturas e debug offline |

## Jogo

- **Compra contínua.** Ao pôr uma cerca, a próxima fica na mão. Sem peça guardada, cada toque compra uma peça e já a põe. **Girar** troca o eixo e **Pronto** larga.
- **Mover e Excluir** funcionam como nas construções. Excluir guarda a peça no depósito.
- **Colisão.** O caminho usa uma grade de resolução dupla em que as arestas com cerca são paredes. Pelas setas há uma folga de 0,15 m.
- **Fazendeiro nunca preso.** Se o destino fica do outro lado da cerca, ele para na beira. Se ele mesmo está cercado e longe, sai andando reto.

## Economia (proposta)

| Modelo | Moedas | XP | Nível | Limite |
|---|---|---|---|---|
| Branca | 150 | 5 | 1 | 400 |
| Preta, azul, verde, rosa | 300 | 5 | 1 | 400 |
| Madeira, concreto | 375 | 5 | 1 | 400 |
| Pequena | 250 | 5 | 1 | 400 |

- Os preços são os de referência do Mini Fazenda.
- O XP vem só na compra; guardar e pôr de novo não dá mais nada. A cerca rende uns 0,03 XP por moeda, cerca de 20 vezes menos que plantar milho, então comprar cerca para subir de nível não compensa.
- O Colheita não tem venda de objeto (Excluir guarda), então não há revenda.

## Servidor e dados

- A migração só acrescenta a coluna `fazendas.cercas` (vazia) e troca funções. Não mexe em nenhuma fazenda existente.
- `estado()` e `visitar()` levam as cercas.
- O save do aparelho importado devolve as cercas como guardadas, até o limite de cada tipo. No modo de migração completa, elas são copiadas como estão.
- **Não aplicada no Supabase real.** Isso espera o ok do Vitor.
- Enquanto o servidor real não tiver a migração, uma cerca posta num jogo online volta como recusa `operacao_desconhecida`. Não dá para publicar a prévia com cercas antes de aplicar a migração.

## Desempenho

O desenho é um MultiMesh por modelo e parte, com 2 a 3 draw calls por modelo usado, qualquer que seja o número de peças.

| Peças | Montar | Instâncias | Draw calls |
|---|---|---|---|
| 100 | 7 ms | 1.172 | 2 |
| 500 | 23 ms | 5.785 | 2 |
| 1.000 | 64 ms | 11.567 | 2 |
| 2.000 | 103 ms | 23.085 | 2 |

- Cada peça da branca tem cerca de 300 triângulos.
- O caminho com 320 arestas de cerca leva menos de 1 ms.
- O redesenho é feito inteiro a cada mudança (abaixo de 0,1 s até 2.000 peças). Se ficar lento em fazendas enormes, dá para refazer só a camada do modelo que mudou.

## Riscos e pendências

- A migração precisa ir para o Supabase real antes de publicar o jogo com cercas.
- Portão e modelos novos: basta uma entrada nova em `data/construcoes.json` com `"tipo": "cerca"` e um estilo em `ModeloDeCerca.ESTILOS`. Portão vai precisar de `"colisao": false` ou de uma regra própria de abrir.
- A miniatura da cerca no card da Feirinha é a foto do modelo comprido (2 m) e fica pequena.
