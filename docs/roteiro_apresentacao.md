# Roteiro de apresentação (≈ 10 minutos)

Antes de começar: rode `./run_all.sh` (ou os scripts no pgAdmin) e deixe o `scripts/demo/demonstracao.sql` aberto.

## 1. Contexto (1 min)

Uma indústria de fertilizantes registra seus pedidos num sistema transacional (banco `producao`). Esse banco é ótimo para gravar pedidos, mas ruim para responder perguntas gerenciais como "quanto vendemos de fosfatados por região nesta safra comparado à anterior?". Por isso criamos um segundo banco, `homologacao`, só com a modelagem dimensional.

## 2. Banco de produção (1 min)

Mostre o `producao/01_tabelas.sql`: tabelas normalizadas, chaves estrangeiras e constraints. Destaque a coluna `atualizado_em` e os triggers de `02_triggers.sql`, que a mantêm sempre correta. É ela que permite a carga incremental.

## 3. Modelo dimensional (3 min) ← parte principal

Abra `homologacao/02_dimensoes_fatos.sql` e o diagrama do README:

- Grão: um item de pedido faturado.
- Cinco dimensões e uma fato; chaves substitutas.
- Dimensão tempo com **safra agrícola** (jul–jun).
- Fórmula N-P-K "quebrada" em três colunas numéricas na `dim_produto`.
- `dim_produto` com **SCD tipo 2**; membro `-1` para venda direta.
- Medidas aditivas e dimensão degenerada (`numero_pedido`).

## 4. Como a homologação é alimentada (2 min)

1. `postgres_fdw`: o banco de homologação enxerga as tabelas de produção no schema `origem`.
2. **Views de staging** (`03_views_staging.sql`): fazem JOINs, limpeza, desnormalização e o rateio de frete com função de janela.
3. **Procedure** `dw.sp_carga_dw()`: chama uma function por tabela, faz UPSERT e grava log.
4. **Trigger SCD2**: o UPDATE da carga vira "encerra versão antiga + cria nova".

## 5. Demonstração ao vivo (3 min)

Execute `demonstracao.sql` parte por parte:

| Parte | O que mostrar |
|---|---|
| 1 | Carga completa e contagem das tabelas; views analíticas (safra × região, ranking) |
| 2 | Em produção: reajuste de preço da ureia, mudança de razão social, pedido novo, pedido cancelado |
| 3 | Carga incremental: o log mostra a venda nova inserida e os itens do pedido cancelado removidos; ureia com **2 versões**; venda nova aponta para a versão 2 e as antigas para a versão 1 |
| 4 | `DELETE` manual na fato é **bloqueado pelo trigger** |
| 5 | Receita do DW = receita de produção (reconciliação) |

## Perguntas prováveis

**Por que não usar só views no lugar das tabelas do DW?**
Views recalculam tudo a cada consulta, lendo produção via rede. Com tabelas, o DW guarda histórico (SCD2), não pesa no sistema de produção e responde rápido.

**Por que SCD2 só no produto?**
Preço e embalagem mudam e afetam a análise de margem e mix de vendas ao longo do tempo. Para cliente e vendedor, o valor atual basta.

**Por que a constraint `EXCLUDE … DEFERRABLE`?**
Ela garante que exista só uma versão "atual" por produto. É verificada no fim da transação porque, durante a troca de versão, as duas linhas ficam como atuais por um instante.

**E se um pedido for cancelado depois de carregado?**
A function da fato remove da fato todo item que deixou de existir na view `stg.vw_vendas` (que só traz pedidos faturados).
