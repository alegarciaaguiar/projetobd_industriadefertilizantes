-- =============================================================================
-- BANCO: producao
-- 01_tabelas.sql - Modelo relacional normalizado (3FN) do sistema de vendas
-- =============================================================================

-- Regiões e estados -----------------------------------------------------------
CREATE TABLE regiao (
    id_regiao   SMALLINT     PRIMARY KEY,
    nome        VARCHAR(20)  NOT NULL UNIQUE
);

CREATE TABLE estado (
    uf          CHAR(2)      PRIMARY KEY,
    nome        VARCHAR(40)  NOT NULL,
    id_regiao   SMALLINT     NOT NULL REFERENCES regiao (id_regiao)
);

-- Clientes ---------------------------------------------------------------------
CREATE TABLE cliente (
    id_cliente     SERIAL        PRIMARY KEY,
    razao_social   VARCHAR(120)  NOT NULL,
    documento      VARCHAR(18)   NOT NULL UNIQUE,      -- CNPJ ou CPF
    tipo_cliente   VARCHAR(20)   NOT NULL
                   CHECK (tipo_cliente IN ('REVENDA', 'COOPERATIVA', 'PRODUTOR RURAL')),
    cidade         VARCHAR(60)   NOT NULL,
    uf             CHAR(2)       NOT NULL REFERENCES estado (uf),
    ativo          BOOLEAN       NOT NULL DEFAULT TRUE,
    criado_em      TIMESTAMPTZ   NOT NULL DEFAULT now(),
    atualizado_em  TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- Produtos ---------------------------------------------------------------------
CREATE TABLE categoria_produto (
    id_categoria  SMALLINT     PRIMARY KEY,
    nome          VARCHAR(40)  NOT NULL UNIQUE
);

CREATE TABLE produto (
    id_produto     SERIAL         PRIMARY KEY,
    codigo_sku     VARCHAR(20)    NOT NULL UNIQUE,
    descricao      VARCHAR(100)   NOT NULL,
    formulacao     VARCHAR(10)    NOT NULL,            -- teores N-P-K, ex.: '04-14-08'
    id_categoria   SMALLINT       NOT NULL REFERENCES categoria_produto (id_categoria),
    embalagem      VARCHAR(12)    NOT NULL
                   CHECK (embalagem IN ('SACO 50KG', 'BIG BAG 1T', 'GRANEL')),
    preco_lista_t  NUMERIC(12,2)  NOT NULL CHECK (preco_lista_t > 0),  -- R$ por tonelada
    ativo          BOOLEAN        NOT NULL DEFAULT TRUE,
    criado_em      TIMESTAMPTZ    NOT NULL DEFAULT now(),
    atualizado_em  TIMESTAMPTZ    NOT NULL DEFAULT now(),
    CONSTRAINT ck_formulacao CHECK (formulacao ~ '^\d{2}-\d{2}-\d{2}$')
);

-- Unidades fabris (misturadoras) e vendedores ---------------------------------
CREATE TABLE unidade_fabril (
    id_unidade     SMALLSERIAL   PRIMARY KEY,
    nome           VARCHAR(60)   NOT NULL UNIQUE,
    cidade         VARCHAR(60)   NOT NULL,
    uf             CHAR(2)       NOT NULL REFERENCES estado (uf),
    criado_em      TIMESTAMPTZ   NOT NULL DEFAULT now(),
    atualizado_em  TIMESTAMPTZ   NOT NULL DEFAULT now()
);

CREATE TABLE vendedor (
    id_vendedor    SERIAL        PRIMARY KEY,
    nome           VARCHAR(80)   NOT NULL,
    email          VARCHAR(120)  NOT NULL UNIQUE,
    uf_atuacao     CHAR(2)       NOT NULL REFERENCES estado (uf),
    ativo          BOOLEAN       NOT NULL DEFAULT TRUE,
    criado_em      TIMESTAMPTZ   NOT NULL DEFAULT now(),
    atualizado_em  TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- Pedidos e itens --------------------------------------------------------------
CREATE TABLE pedido (
    id_pedido         SERIAL         PRIMARY KEY,
    numero_pedido     VARCHAR(12)    NOT NULL UNIQUE,
    id_cliente        INT            NOT NULL REFERENCES cliente (id_cliente),
    id_vendedor       INT            REFERENCES vendedor (id_vendedor),  -- NULL = venda direta
    id_unidade        SMALLINT       NOT NULL REFERENCES unidade_fabril (id_unidade),
    data_pedido       DATE           NOT NULL,
    data_faturamento  DATE,
    status            VARCHAR(10)    NOT NULL DEFAULT 'ABERTO'
                      CHECK (status IN ('ABERTO', 'FATURADO', 'CANCELADO')),
    valor_frete       NUMERIC(12,2)  NOT NULL DEFAULT 0 CHECK (valor_frete >= 0),
    criado_em         TIMESTAMPTZ    NOT NULL DEFAULT now(),
    atualizado_em     TIMESTAMPTZ    NOT NULL DEFAULT now(),
    CONSTRAINT ck_faturamento CHECK (
        (status = 'FATURADO' AND data_faturamento IS NOT NULL AND data_faturamento >= data_pedido)
        OR (status <> 'FATURADO')
    )
);

CREATE TABLE item_pedido (
    id_item              SERIAL         PRIMARY KEY,
    id_pedido            INT            NOT NULL REFERENCES pedido (id_pedido) ON DELETE CASCADE,
    id_produto           INT            NOT NULL REFERENCES produto (id_produto),
    quantidade_t         NUMERIC(12,3)  NOT NULL CHECK (quantidade_t > 0),   -- toneladas
    preco_unitario_t     NUMERIC(12,2)  CHECK (preco_unitario_t > 0),        -- preenchido por trigger se nulo
    percentual_desconto  NUMERIC(5,2)   NOT NULL DEFAULT 0
                         CHECK (percentual_desconto BETWEEN 0 AND 30),
    criado_em            TIMESTAMPTZ    NOT NULL DEFAULT now(),
    atualizado_em        TIMESTAMPTZ    NOT NULL DEFAULT now(),
    CONSTRAINT uq_item_produto UNIQUE (id_pedido, id_produto)
);

CREATE INDEX ix_pedido_cliente       ON pedido (id_cliente);
CREATE INDEX ix_pedido_atualizado_em ON pedido (atualizado_em);
CREATE INDEX ix_item_pedido_pedido   ON item_pedido (id_pedido);
CREATE INDEX ix_item_atualizado_em   ON item_pedido (atualizado_em);
