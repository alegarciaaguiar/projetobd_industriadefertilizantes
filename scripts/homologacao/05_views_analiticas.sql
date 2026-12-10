-- =============================================================================
-- BANCO: homologacao
-- 05_views_analiticas.sql - VIEWS de consumo do modelo dimensional
--
-- São as consultas "prontas" que um analista ou ferramenta de BI usaria.
-- Mostram por que o modelo estrela facilita a análise: poucos JOINs,
-- sempre da fato para as dimensões.
-- =============================================================================


-- Visão "achatada" (fato + todas as dimensões): boa para Excel / Power BI ----
CREATE OR REPLACE VIEW dw.vw_vendas_detalhada AS
SELECT
    f.numero_pedido,
    tp.data                 AS data_pedido,
    tf.data                 AS data_faturamento,
    tf.ano_mes,
    tf.safra,
    tf.periodo_safra,
    c.razao_social          AS cliente,
    c.tipo_cliente,
    c.cidade,
    c.uf,
    c.regiao,
    p.codigo_sku,
    p.descricao             AS produto,
    p.formulacao,
    p.categoria,
    p.embalagem,
    p.versao                AS versao_produto,
    v.nome                  AS vendedor,
    u.nome                  AS unidade_fabril,
    f.quantidade_t,
    f.preco_unitario_t,
    f.valor_bruto,
    f.valor_desconto,
    f.valor_liquido,
    f.valor_frete_rateado,
    f.dias_para_faturar
FROM dw.fato_vendas  f
JOIN dw.dim_tempo    tp ON tp.sk_tempo    = f.sk_tempo_pedido
JOIN dw.dim_tempo    tf ON tf.sk_tempo    = f.sk_tempo_faturamento
JOIN dw.dim_cliente  c  ON c.sk_cliente   = f.sk_cliente
JOIN dw.dim_produto  p  ON p.sk_produto   = f.sk_produto
JOIN dw.dim_vendedor v  ON v.sk_vendedor  = f.sk_vendedor
JOIN dw.dim_unidade  u  ON u.sk_unidade   = f.sk_unidade;


-- Vendas por safra e região ---------------------------------------------------
CREATE OR REPLACE VIEW dw.vw_vendas_safra_regiao AS
SELECT
    t.safra,
    c.regiao,
    count(DISTINCT f.numero_pedido)                         AS qtd_pedidos,
    round(sum(f.quantidade_t), 1)                           AS toneladas,
    sum(f.valor_liquido)                                    AS receita_liquida,
    round(sum(f.valor_liquido) / sum(f.quantidade_t), 2)    AS preco_medio_t
FROM dw.fato_vendas f
JOIN dw.dim_tempo   t ON t.sk_tempo   = f.sk_tempo_faturamento
JOIN dw.dim_cliente c ON c.sk_cliente = f.sk_cliente
GROUP BY t.safra, c.regiao;


-- Ranking de produtos por safra (função de janela RANK) ----------------------
CREATE OR REPLACE VIEW dw.vw_ranking_produtos_safra AS
SELECT
    t.safra,
    p.codigo_sku,
    p.descricao,
    p.categoria,
    round(sum(f.quantidade_t), 1)                           AS toneladas,
    sum(f.valor_liquido)                                    AS receita_liquida,
    RANK() OVER (PARTITION BY t.safra ORDER BY sum(f.valor_liquido) DESC) AS posicao
FROM dw.fato_vendas f
JOIN dw.dim_tempo   t ON t.sk_tempo   = f.sk_tempo_faturamento
JOIN dw.dim_produto p ON p.sk_produto = f.sk_produto
GROUP BY t.safra, p.codigo_sku, p.descricao, p.categoria;


-- Comparativo entre safras por categoria (função de janela LAG) --------------
CREATE OR REPLACE VIEW dw.vw_comparativo_safras AS
WITH base AS (
    SELECT t.safra, p.categoria,
           sum(f.quantidade_t)  AS toneladas,
           sum(f.valor_liquido) AS receita
    FROM dw.fato_vendas f
    JOIN dw.dim_tempo   t ON t.sk_tempo   = f.sk_tempo_faturamento
    JOIN dw.dim_produto p ON p.sk_produto = f.sk_produto
    GROUP BY t.safra, p.categoria
)
SELECT
    safra,
    categoria,
    round(toneladas, 1)                                          AS toneladas,
    receita,
    LAG(receita) OVER (PARTITION BY categoria ORDER BY safra)    AS receita_safra_anterior,
    round(100.0 * (receita - LAG(receita) OVER (PARTITION BY categoria ORDER BY safra))
          / NULLIF(LAG(receita) OVER (PARTITION BY categoria ORDER BY safra), 0), 1) AS variacao_pct
FROM base;


-- Desempenho dos vendedores ---------------------------------------------------
CREATE OR REPLACE VIEW dw.vw_desempenho_vendedor AS
SELECT
    v.nome                                                  AS vendedor,
    v.uf_atuacao,
    count(DISTINCT f.numero_pedido)                         AS qtd_pedidos,
    round(sum(f.quantidade_t), 1)                           AS toneladas,
    sum(f.valor_liquido)                                    AS receita_liquida,
    round(sum(f.valor_liquido) / count(DISTINCT f.numero_pedido), 2) AS ticket_medio,
    round(100.0 * sum(f.valor_desconto) / sum(f.valor_bruto), 2)     AS desconto_medio_pct
FROM dw.fato_vendas  f
JOIN dw.dim_vendedor v ON v.sk_vendedor = f.sk_vendedor
GROUP BY v.nome, v.uf_atuacao;


-- Histórico de versões dos produtos (mostra o SCD tipo 2 funcionando) -------
CREATE OR REPLACE VIEW dw.vw_historico_produto AS
SELECT
    id_produto_origem,
    codigo_sku,
    versao,
    preco_lista_t,
    embalagem,
    categoria,
    dt_inicio_vigencia,
    dt_fim_vigencia,
    registro_atual
FROM dw.dim_produto
ORDER BY codigo_sku, versao;


-- VIEW MATERIALIZADA: resumo mensal pré-calculado ----------------------------
-- Diferente da view comum, guarda o resultado em disco (consulta instantânea).
-- É atualizada pela procedure de carga com REFRESH MATERIALIZED VIEW.
CREATE MATERIALIZED VIEW dw.mv_resumo_mensal AS
SELECT
    t.ano_mes,
    t.safra,
    p.categoria,
    c.regiao,
    round(sum(f.quantidade_t), 1)  AS toneladas,
    sum(f.valor_liquido)           AS receita_liquida,
    sum(f.valor_frete_rateado)     AS frete
FROM dw.fato_vendas f
JOIN dw.dim_tempo   t ON t.sk_tempo   = f.sk_tempo_faturamento
JOIN dw.dim_produto p ON p.sk_produto = f.sk_produto
JOIN dw.dim_cliente c ON c.sk_cliente = f.sk_cliente
GROUP BY t.ano_mes, t.safra, p.categoria, c.regiao
WITH NO DATA;

CREATE UNIQUE INDEX ux_mv_resumo_mensal
    ON dw.mv_resumo_mensal (ano_mes, categoria, regiao);
