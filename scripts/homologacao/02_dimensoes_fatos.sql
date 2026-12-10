-- =============================================================================
-- BANCO: homologacao
-- 02_dimensoes_fatos.sql - Modelagem dimensional (esquema estrela)
--
-- Processo de negócio: VENDA FATURADA de fertilizantes
-- Grão da fato:        1 linha por item de pedido faturado
--
--                     dim_tempo (pedido / faturamento)
--                               |
--   dim_cliente ---- FATO_VENDAS ---- dim_produto (SCD tipo 2)
--                     /         \
--             dim_vendedor   dim_unidade
--
-- Convenções:
--   sk_*            chave substituta (surrogate key) gerada no DW
--   id_*_origem     chave natural vinda do banco de produção
--   sk = -1         membro "Não informado" (evita FK nula na fato)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- DIMENSÃO TEMPO
-- Chave inteira no formato AAAAMMDD. Inclui o conceito de SAFRA agrícola
-- (jul/AAAA a jun/AAAA+1), essencial para analisar vendas de fertilizantes.
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_tempo (
    sk_tempo         INT          PRIMARY KEY,          -- ex.: 20251015
    data             DATE         NOT NULL UNIQUE,
    ano              SMALLINT     NOT NULL,
    semestre         SMALLINT     NOT NULL,
    trimestre        SMALLINT     NOT NULL,
    mes              SMALLINT     NOT NULL,
    nome_mes         VARCHAR(10)  NOT NULL,
    ano_mes          CHAR(7)      NOT NULL,             -- '2025-10'
    dia              SMALLINT     NOT NULL,
    dia_semana       SMALLINT     NOT NULL,             -- 1=segunda ... 7=domingo
    nome_dia_semana  VARCHAR(10)  NOT NULL,
    fim_de_semana    BOOLEAN      NOT NULL,
    safra            CHAR(5)      NOT NULL,             -- '25/26'
    periodo_safra    VARCHAR(40)  NOT NULL              -- fase do calendário agrícola
);


-- -----------------------------------------------------------------------------
-- DIMENSÃO CLIENTE  (SCD tipo 1: alterações sobrescrevem o valor anterior)
-- Desnormalizada: estado e região ficam na própria dimensão (sem snowflake).
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_cliente (
    sk_cliente          SERIAL        PRIMARY KEY,
    id_cliente_origem   INT           NOT NULL UNIQUE,
    razao_social        VARCHAR(120)  NOT NULL,
    documento           VARCHAR(18)   NOT NULL,
    tipo_documento      CHAR(4)       NOT NULL,         -- CNPJ / CPF
    tipo_cliente        VARCHAR(20)   NOT NULL,
    cidade              VARCHAR(60)   NOT NULL,
    uf                  CHAR(2)       NOT NULL,
    estado              VARCHAR(40)   NOT NULL,
    regiao              VARCHAR(20)   NOT NULL,
    ativo               BOOLEAN       NOT NULL,
    dt_carga            TIMESTAMPTZ   NOT NULL DEFAULT now(),
    dt_atualizacao      TIMESTAMPTZ   NOT NULL DEFAULT now()
);


-- -----------------------------------------------------------------------------
-- DIMENSÃO PRODUTO  (SCD tipo 2: guarda o histórico de versões)
-- Se mudar preço de lista, embalagem ou categoria, a versão atual é encerrada
-- e uma nova versão é criada (ver trigger em 04_triggers.sql). Assim, uma venda
-- antiga continua apontando para o produto como ele era na época da venda.
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_produto (
    sk_produto           SERIAL         PRIMARY KEY,
    id_produto_origem    INT            NOT NULL,
    codigo_sku           VARCHAR(20)    NOT NULL,
    descricao            VARCHAR(100)   NOT NULL,
    formulacao           VARCHAR(10)    NOT NULL,
    teor_n               SMALLINT       NOT NULL,       -- % de Nitrogênio
    teor_p               SMALLINT       NOT NULL,       -- % de Fósforo (P2O5)
    teor_k               SMALLINT       NOT NULL,       -- % de Potássio (K2O)
    categoria            VARCHAR(40)    NOT NULL,
    embalagem            VARCHAR(12)    NOT NULL,
    preco_lista_t        NUMERIC(12,2)  NOT NULL,
    ativo                BOOLEAN        NOT NULL,
    -- controle de versão SCD2
    versao               SMALLINT       NOT NULL DEFAULT 1,
    dt_inicio_vigencia   DATE           NOT NULL DEFAULT DATE '1900-01-01',
    dt_fim_vigencia      DATE           NOT NULL DEFAULT DATE '9999-12-31',
    registro_atual       BOOLEAN        NOT NULL DEFAULT TRUE,
    dt_carga             TIMESTAMPTZ    NOT NULL DEFAULT now(),
    CONSTRAINT uq_produto_versao UNIQUE (id_produto_origem, versao),
    -- No máximo UMA versão atual por produto. É DEFERRABLE porque, durante a
    -- troca de versão, a nova linha é inserida antes da antiga ser encerrada;
    -- a regra é verificada no fim da transação.
    CONSTRAINT ex_produto_uma_versao_atual
        EXCLUDE USING btree (id_produto_origem WITH =)
        WHERE (registro_atual)
        DEFERRABLE INITIALLY DEFERRED
);

CREATE INDEX ix_dim_produto_vigencia
    ON dw.dim_produto (id_produto_origem, dt_inicio_vigencia, dt_fim_vigencia);


-- -----------------------------------------------------------------------------
-- DIMENSÃO VENDEDOR (SCD tipo 1)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_vendedor (
    sk_vendedor          SERIAL        PRIMARY KEY,
    id_vendedor_origem   INT           UNIQUE,          -- NULL só no membro -1
    nome                 VARCHAR(80)   NOT NULL,
    email                VARCHAR(120),
    uf_atuacao           CHAR(2),
    regiao_atuacao       VARCHAR(20),
    ativo                BOOLEAN       NOT NULL,
    dt_carga             TIMESTAMPTZ   NOT NULL DEFAULT now(),
    dt_atualizacao       TIMESTAMPTZ   NOT NULL DEFAULT now()
);


-- -----------------------------------------------------------------------------
-- DIMENSÃO UNIDADE FABRIL (SCD tipo 1)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_unidade (
    sk_unidade          SERIAL        PRIMARY KEY,
    id_unidade_origem   INT           NOT NULL UNIQUE,
    nome                VARCHAR(60)   NOT NULL,
    cidade              VARCHAR(60)   NOT NULL,
    uf                  CHAR(2)       NOT NULL,
    regiao              VARCHAR(20)   NOT NULL,
    dt_carga            TIMESTAMPTZ   NOT NULL DEFAULT now(),
    dt_atualizacao      TIMESTAMPTZ   NOT NULL DEFAULT now()
);


-- Membros "Não informado" (sk = -1) ------------------------------------------
INSERT INTO dw.dim_vendedor (sk_vendedor, id_vendedor_origem, nome, ativo)
VALUES (-1, NULL, 'VENDA DIRETA / NÃO INFORMADO', TRUE);


-- -----------------------------------------------------------------------------
-- FATO VENDAS
-- Medidas aditivas: quantidade, valores. Preço unitário é não-aditivo
-- (guardado para conferência; para análise use valor / quantidade).
-- numero_pedido é uma DIMENSÃO DEGENERADA (atributo sem tabela própria).
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fato_vendas (
    sk_venda               BIGSERIAL      PRIMARY KEY,
    -- chaves das dimensões
    sk_tempo_pedido        INT            NOT NULL REFERENCES dw.dim_tempo (sk_tempo),
    sk_tempo_faturamento   INT            NOT NULL REFERENCES dw.dim_tempo (sk_tempo),
    sk_cliente             INT            NOT NULL REFERENCES dw.dim_cliente (sk_cliente),
    sk_produto             INT            NOT NULL REFERENCES dw.dim_produto (sk_produto),
    sk_vendedor            INT            NOT NULL REFERENCES dw.dim_vendedor (sk_vendedor),
    sk_unidade             INT            NOT NULL REFERENCES dw.dim_unidade (sk_unidade),
    -- dimensão degenerada e rastreabilidade
    numero_pedido          VARCHAR(12)    NOT NULL,
    id_item_origem         INT            NOT NULL UNIQUE,
    -- medidas
    quantidade_t           NUMERIC(12,3)  NOT NULL,
    preco_unitario_t       NUMERIC(12,2)  NOT NULL,
    valor_bruto            NUMERIC(14,2)  NOT NULL,
    valor_desconto         NUMERIC(14,2)  NOT NULL,
    valor_liquido          NUMERIC(14,2)  NOT NULL,
    valor_frete_rateado    NUMERIC(14,2)  NOT NULL,
    dias_para_faturar      SMALLINT       NOT NULL,
    dt_carga               TIMESTAMPTZ    NOT NULL DEFAULT now()
);

-- Índices nas chaves estrangeiras (consultas sempre filtram/agrupam por elas)
CREATE INDEX ix_fv_tempo_fat  ON dw.fato_vendas (sk_tempo_faturamento);
CREATE INDEX ix_fv_cliente    ON dw.fato_vendas (sk_cliente);
CREATE INDEX ix_fv_produto    ON dw.fato_vendas (sk_produto);
CREATE INDEX ix_fv_vendedor   ON dw.fato_vendas (sk_vendedor);
CREATE INDEX ix_fv_unidade    ON dw.fato_vendas (sk_unidade);
CREATE INDEX ix_fv_pedido     ON dw.fato_vendas (numero_pedido);


-- -----------------------------------------------------------------------------
-- CONTROLE DE CARGA
-- -----------------------------------------------------------------------------
CREATE TABLE controle.log_carga (
    id_carga           SERIAL       PRIMARY KEY,
    tipo_carga         VARCHAR(12)  NOT NULL CHECK (tipo_carga IN ('COMPLETA', 'INCREMENTAL')),
    inicio             TIMESTAMPTZ  NOT NULL,
    fim                TIMESTAMPTZ,
    marca_d_agua       TIMESTAMPTZ,       -- considera mudanças em produção após este instante
    linhas_cliente     INT,
    linhas_produto     INT,
    linhas_vendedor    INT,
    linhas_unidade     INT,
    linhas_fato_upsert INT,
    linhas_fato_delete INT,
    status             VARCHAR(10)  NOT NULL DEFAULT 'EXECUTANDO'
);


COMMENT ON TABLE dw.dim_tempo    IS 'Dimensão calendário com safra agrícola';
COMMENT ON TABLE dw.dim_cliente  IS 'Dimensão cliente - SCD tipo 1';
COMMENT ON TABLE dw.dim_produto  IS 'Dimensão produto - SCD tipo 2 (histórico de preço/embalagem/categoria)';
COMMENT ON TABLE dw.dim_vendedor IS 'Dimensão vendedor - SCD tipo 1, membro -1 = venda direta';
COMMENT ON TABLE dw.dim_unidade  IS 'Dimensão unidade fabril (misturadora) - SCD tipo 1';
COMMENT ON TABLE dw.fato_vendas  IS 'Fato de vendas faturadas - grão: item de pedido';
