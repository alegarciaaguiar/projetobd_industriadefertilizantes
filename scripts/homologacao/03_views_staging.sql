-- =============================================================================
-- BANCO: homologacao
-- 03_views_staging.sql - VIEWS que alimentam o modelo dimensional
--
-- Cada view lê as tabelas de produção (via schema "origem"), faz os JOINs,
-- a desnormalização e os cálculos, e entrega os dados já no formato da
-- dimensão/fato correspondente. As procedures de carga só precisam copiar
-- o resultado dessas views para o DW.
-- =============================================================================


-- Cliente: junta estado e região (desnormalização) e identifica CPF/CNPJ -----
CREATE OR REPLACE VIEW stg.vw_cliente AS
SELECT
    c.id_cliente                                    AS id_cliente_origem,
    upper(trim(c.razao_social))                     AS razao_social,
    c.documento,
    CASE WHEN length(regexp_replace(c.documento, '\D', '', 'g')) = 14
         THEN 'CNPJ' ELSE 'CPF' END                 AS tipo_documento,
    c.tipo_cliente,
    initcap(trim(c.cidade))                         AS cidade,
    c.uf,
    e.nome                                          AS estado,
    r.nome                                          AS regiao,
    c.ativo,
    c.atualizado_em
FROM origem.cliente c
JOIN origem.estado  e ON e.uf        = c.uf
JOIN origem.regiao  r ON r.id_regiao = e.id_regiao;


-- Produto: junta categoria e "quebra" a formulação N-P-K em três colunas ----
CREATE OR REPLACE VIEW stg.vw_produto AS
SELECT
    p.id_produto                                    AS id_produto_origem,
    p.codigo_sku,
    p.descricao,
    p.formulacao,
    split_part(p.formulacao, '-', 1)::SMALLINT      AS teor_n,
    split_part(p.formulacao, '-', 2)::SMALLINT      AS teor_p,
    split_part(p.formulacao, '-', 3)::SMALLINT      AS teor_k,
    cp.nome                                         AS categoria,
    p.embalagem,
    p.preco_lista_t,
    p.ativo,
    p.atualizado_em
FROM origem.produto           p
JOIN origem.categoria_produto cp ON cp.id_categoria = p.id_categoria;


-- Vendedor -------------------------------------------------------------------
CREATE OR REPLACE VIEW stg.vw_vendedor AS
SELECT
    v.id_vendedor                                   AS id_vendedor_origem,
    v.nome,
    lower(v.email)                                  AS email,
    v.uf_atuacao,
    r.nome                                          AS regiao_atuacao,
    v.ativo,
    v.atualizado_em
FROM origem.vendedor v
JOIN origem.estado   e ON e.uf        = v.uf_atuacao
JOIN origem.regiao   r ON r.id_regiao = e.id_regiao;


-- Unidade fabril -------------------------------------------------------------
CREATE OR REPLACE VIEW stg.vw_unidade AS
SELECT
    u.id_unidade                                    AS id_unidade_origem,
    u.nome,
    u.cidade,
    u.uf,
    r.nome                                          AS regiao,
    u.atualizado_em
FROM origem.unidade_fabril u
JOIN origem.estado         e ON e.uf        = u.uf
JOIN origem.regiao         r ON r.id_regiao = e.id_regiao;


-- Vendas: uma linha por item de pedido FATURADO -----------------------------
-- Calcula valores e RATEIA O FRETE do pedido entre os itens, proporcionalmente
-- ao valor líquido de cada item (função de janela SUM() OVER).
CREATE OR REPLACE VIEW stg.vw_vendas AS
WITH itens AS (
    SELECT
        i.id_item,
        p.id_pedido,
        p.numero_pedido,
        p.id_cliente,
        p.id_vendedor,
        p.id_unidade,
        i.id_produto,
        p.data_pedido,
        p.data_faturamento,
        p.valor_frete,
        i.quantidade_t,
        i.preco_unitario_t,
        round(i.quantidade_t * i.preco_unitario_t, 2)                         AS valor_bruto,
        round(i.quantidade_t * i.preco_unitario_t * i.percentual_desconto / 100, 2) AS valor_desconto,
        GREATEST(p.atualizado_em, i.atualizado_em)                            AS atualizado_em
    FROM origem.pedido      p
    JOIN origem.item_pedido i ON i.id_pedido = p.id_pedido
    WHERE p.status = 'FATURADO'
)
SELECT
    id_item                                         AS id_item_origem,
    id_pedido                                       AS id_pedido_origem,
    numero_pedido,
    id_cliente,
    id_vendedor,
    id_unidade,
    id_produto,
    data_pedido,
    data_faturamento,
    to_char(data_pedido,      'YYYYMMDD')::INT      AS sk_tempo_pedido,
    to_char(data_faturamento, 'YYYYMMDD')::INT      AS sk_tempo_faturamento,
    quantidade_t,
    preco_unitario_t,
    valor_bruto,
    valor_desconto,
    valor_bruto - valor_desconto                    AS valor_liquido,
    round(
        valor_frete * (valor_bruto - valor_desconto)
        / NULLIF(SUM(valor_bruto - valor_desconto) OVER (PARTITION BY id_pedido), 0)
    , 2)                                            AS valor_frete_rateado,
    (data_faturamento - data_pedido)                AS dias_para_faturar,
    atualizado_em
FROM itens;
