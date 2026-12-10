# DW Fertilizantes: modelagem dimensional entre bancos (Produção → Homologação)

Projeto da 2ª nota da disciplina **Banco de Dados 2**.

**Integrantes:** Alessandra ______________________ · ______________________

**Tema:** vendas de uma indústria de fertilizantes (formulados NPK, ureia, MAP, KCl), com clientes em várias regiões agrícolas do Brasil e unidades misturadoras em BA, MT, MG e PR.

**SGBD:** PostgreSQL 14+ (testado no 16)

---

## O que o projeto faz

Existem dois bancos de dados:

| Banco | Papel | Conteúdo |
|---|---|---|
| `producao` | Sistema transacional (OLTP) | Tabelas normalizadas: clientes, produtos, pedidos, itens… |
| `homologacao` | Data Warehouse | **Apenas** a modelagem dimensional: 5 dimensões e 1 fato |

O banco de homologação é alimentado a partir de produção por **views** e **procedures**, com apoio de **triggers** nos dois bancos.

```
 PRODUCAO (OLTP)                         HOMOLOGACAO (DW)
 ┌──────────────┐   postgres_fdw   ┌───────────────┐   views    ┌────────────────┐  procedures  ┌──────────────────┐
 │ cliente      │ ───────────────► │ origem.*      │ ─────────► │ stg.vw_*       │ ───────────► │ dw.dim_*         │
 │ produto      │  (tabelas        │ (espelho das  │ (limpeza,  │ (dados já no   │ (UPSERT,     │ dw.fato_vendas   │
 │ pedido       │   estrangeiras)  │  tabelas)     │  JOINs,    │  formato do    │  SCD1/SCD2,  │                  │
 │ item_pedido  │                  └───────────────┘  cálculos) │  DW)           │  incremental)└────────┬─────────┘
 └──────────────┘                                              └────────────────┘                       │
  triggers: atualizado_em                                                         views analíticas ◄────┘
```

## Assuntos da disciplina utilizados

| Assunto | Onde | Para quê |
|---|---|---|
| **Views** (obrigatório) | `homologacao/03_views_staging.sql` | 5 views de *staging* que transformam os dados de produção no formato das dimensões/fato (alimentam a homologação) |
| | `homologacao/05_views_analiticas.sql` | 6 views de consumo (ranking com `RANK()`, comparativo de safras com `LAG()`, visão achatada para BI) + 1 **view materializada** |
| **Triggers** | `producao/02_triggers.sql` | Mantêm `atualizado_em` (base da carga incremental), preenchem preço padrão do item, propagam alteração de item para o pedido |
| | `homologacao/04_triggers.sql` | **SCD tipo 2 automático** na `dim_produto`, data de atualização nas dimensões tipo 1 e **proteção da fato** contra alteração manual |
| **Functions / Procedures** | `homologacao/06_procedures_carga.sql` | Uma function por dimensão/fato + a procedure `dw.sp_carga_dw()` que orquestra a carga completa ou incremental e grava log |

Extras: índices, constraints (`CHECK`, `UNIQUE`, `EXCLUDE … DEFERRABLE`), funções de janela, `ON CONFLICT` (UPSERT), `postgres_fdw`.

## Modelo dimensional (esquema estrela)

**Processo de negócio:** venda faturada · **Grão:** um item de pedido faturado

```mermaid
erDiagram
    FATO_VENDAS }o--|| DIM_TEMPO : "sk_tempo_pedido / sk_tempo_faturamento"
    FATO_VENDAS }o--|| DIM_CLIENTE : sk_cliente
    FATO_VENDAS }o--|| DIM_PRODUTO : sk_produto
    FATO_VENDAS }o--|| DIM_VENDEDOR : sk_vendedor
    FATO_VENDAS }o--|| DIM_UNIDADE : sk_unidade

    FATO_VENDAS {
        bigint sk_venda PK
        int sk_tempo_pedido FK
        int sk_tempo_faturamento FK
        int sk_cliente FK
        int sk_produto FK
        int sk_vendedor FK
        int sk_unidade FK
        varchar numero_pedido "dimensão degenerada"
        numeric quantidade_t
        numeric valor_bruto
        numeric valor_desconto
        numeric valor_liquido
        numeric valor_frete_rateado
        smallint dias_para_faturar
    }
    DIM_TEMPO {
        int sk_tempo PK "AAAAMMDD"
        date data
        smallint ano
        smallint mes
        char safra "ex.: 25/26"
        varchar periodo_safra
    }
    DIM_CLIENTE {
        int sk_cliente PK
        int id_cliente_origem
        varchar razao_social
        varchar tipo_cliente
        varchar uf
        varchar regiao
    }
    DIM_PRODUTO {
        int sk_produto PK
        int id_produto_origem
        varchar formulacao "N-P-K"
        smallint teor_n
        smallint teor_p
        smallint teor_k
        varchar categoria
        numeric preco_lista_t
        smallint versao "SCD2"
        date dt_inicio_vigencia
        date dt_fim_vigencia
        boolean registro_atual
    }
    DIM_VENDEDOR {
        int sk_vendedor PK "-1 = venda direta"
        varchar nome
        char uf_atuacao
    }
    DIM_UNIDADE {
        int sk_unidade PK
        varchar nome
        char uf
    }
```

Decisões de modelagem:

- **Chaves substitutas** (`sk_*`) em todas as dimensões; a chave de produção fica em `id_*_origem`.
- **`dim_tempo` com safra agrícola** (julho a junho), que é como o setor de fertilizantes enxerga o ano.
- **`dim_produto` é SCD tipo 2**: se o preço de lista, a embalagem ou a categoria mudam, nasce uma nova versão. Vendas antigas continuam ligadas à versão da época (a carga busca a versão vigente na data de faturamento).
- **Demais dimensões são SCD tipo 1** (sobrescrevem).
- **Membro "não informado"** (`sk_vendedor = -1`) para vendas diretas, evitando FK nula.
- **Frete rateado** entre os itens do pedido proporcionalmente ao valor (função de janela na view `stg.vw_vendas`).
- **Carga incremental** por marca d'água: só reprocessa o que mudou em produção desde a última carga bem-sucedida.

## Estrutura do repositório

```
scripts/
├── 00_criar_bancos.sql               cria os bancos producao e homologacao
├── producao/
│   ├── 01_tabelas.sql                modelo relacional (OLTP)
│   ├── 02_triggers.sql               triggers de produção
│   └── 03_dados.sql                  ~1.000 pedidos fictícios (2024-2026)
├── homologacao/                      ◄── ENTREGA PRINCIPAL (dimensões e fatos)
│   ├── 01_conexao_producao.sql       postgres_fdw + schemas
│   ├── 02_dimensoes_fatos.sql        CREATE TABLE das dimensões e da fato
│   ├── 03_views_staging.sql          views que alimentam o DW
│   ├── 04_triggers.sql               SCD2, auditoria, proteção da fato
│   ├── 05_views_analiticas.sql       views de consumo + view materializada
│   └── 06_procedures_carga.sql       functions e procedure de carga
└── demo/
    └── demonstracao.sql              roteiro executável da apresentação
docs/
└── roteiro_apresentacao.md
run_all.sh                            monta tudo do zero
```

## Como executar

### Opção 1: terminal (psql)

1. Abra `scripts/homologacao/01_conexao_producao.sql` e ajuste **usuário e senha** do PostgreSQL no `CREATE USER MAPPING`.
2. Execute:

```bash
PGUSER=postgres PGPASSWORD=suasenha ./run_all.sh
PGPASSWORD=suasenha psql -U postgres -h localhost -f scripts/demo/demonstracao.sql
```

### Opção 2: pgAdmin / DBeaver

1. Conectado ao banco `postgres`, rode `00_criar_bancos.sql` (um comando por vez).
2. Conectado ao banco **producao**, rode os scripts de `producao/` na ordem 01 → 03.
3. Conectado ao banco **homologacao**, rode os scripts de `homologacao/` na ordem 01 → 06.
4. Ainda em homologacao: `CALL dw.sp_carga_dw('COMPLETA');`

### Comandos úteis

```sql
CALL dw.sp_carga_dw('COMPLETA');     -- reprocessa tudo
CALL dw.sp_carga_dw();               -- incremental
SELECT * FROM controle.log_carga;    -- histórico das cargas
SELECT * FROM dw.vw_vendas_safra_regiao;
SELECT * FROM dw.vw_ranking_produtos_safra WHERE posicao <= 3;
SELECT * FROM dw.vw_historico_produto;
```

## Resultado da conferência (reconciliação)

Após a carga, a receita líquida e o frete na fato batem com os valores calculados direto do banco de produção (a parte 5 do `demonstracao.sql` mostra isso). No frete pode aparecer diferença de R$ 0,01, que vem do arredondamento do rateio entre itens.

## Limitações conhecidas

- A carga roda em uma única transação: se algo falhar, nada é gravado (nem o log da tentativa).
- A marca d'água usa o horário de início da última carga. Em um ambiente com muitas transações simultâneas, o ideal seria uma fila de alterações (*outbox*) alimentada por trigger em produção.
- A senha no `USER MAPPING` está em texto claro, o que é aceitável só em ambiente acadêmico.
