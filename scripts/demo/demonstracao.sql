-- =============================================================================
-- demonstracao.sql - Roteiro para a APRESENTAÇÃO
--
-- Rodar no psql:  psql -U postgres -f scripts/demo/demonstracao.sql
-- (No pgAdmin, abra uma Query Tool em cada banco e rode os blocos de cada parte.)
-- =============================================================================

\echo '================================================================'
\echo ' PARTE 1 - Carga COMPLETA do banco de homologação'
\echo '================================================================'
\c homologacao

CALL dw.sp_carga_dw('COMPLETA');

SELECT 'dim_tempo'    AS tabela, count(*) AS linhas FROM dw.dim_tempo
UNION ALL SELECT 'dim_cliente',  count(*) FROM dw.dim_cliente
UNION ALL SELECT 'dim_produto',  count(*) FROM dw.dim_produto
UNION ALL SELECT 'dim_vendedor', count(*) FROM dw.dim_vendedor
UNION ALL SELECT 'dim_unidade',  count(*) FROM dw.dim_unidade
UNION ALL SELECT 'fato_vendas',  count(*) FROM dw.fato_vendas;

\echo '--- Vendas por safra e região (VIEW analítica) ---'
SELECT * FROM dw.vw_vendas_safra_regiao ORDER BY safra, receita_liquida DESC;

\echo '--- Top 3 produtos por safra (RANK) ---'
SELECT safra, posicao, codigo_sku, descricao, receita_liquida
  FROM dw.vw_ranking_produtos_safra
 WHERE posicao <= 3
 ORDER BY safra, posicao;


\echo '================================================================'
\echo ' PARTE 2 - Mudanças no banco de PRODUÇÃO'
\echo '================================================================'
\c producao

-- a) reajuste de 8% no preço da Ureia granel  -> deve gerar versão 2 (SCD2)
UPDATE produto SET preco_lista_t = round(preco_lista_t * 1.08, 2)
 WHERE codigo_sku = 'URE-450000-GR';

-- b) cliente mudou a razão social              -> sobrescreve (SCD1)
UPDATE cliente SET razao_social = 'Agro Oeste Insumos e Sementes Ltda'
 WHERE documento = '11.111.111/0001-01';

-- c) novo pedido faturado hoje, com o preço novo (o trigger de produção
--    preenche o preço unitário a partir do preço de lista)
INSERT INTO pedido (numero_pedido, id_cliente, id_vendedor, id_unidade,
                    data_pedido, data_faturamento, status, valor_frete)
VALUES ('PV900001', 1, 1, 1, current_date, current_date, 'FATURADO', 3500.00);

INSERT INTO item_pedido (id_pedido, id_produto, quantidade_t)
SELECT p.id_pedido, pr.id_produto, 40
  FROM pedido p, produto pr
 WHERE p.numero_pedido = 'PV900001' AND pr.codigo_sku = 'URE-450000-GR';

-- d) o primeiro pedido faturado da base foi cancelado -> deve sair da fato
UPDATE pedido SET status = 'CANCELADO', data_faturamento = NULL
 WHERE id_pedido = (SELECT min(id_pedido) FROM pedido WHERE status = 'FATURADO');


\echo '================================================================'
\echo ' PARTE 3 - Carga INCREMENTAL e conferência'
\echo '================================================================'
\c homologacao

CALL dw.sp_carga_dw();   -- só processa o que mudou desde a última carga

\echo '--- Log das cargas ---'
SELECT id_carga, tipo_carga, marca_d_agua, linhas_cliente, linhas_produto,
       linhas_fato_upsert, linhas_fato_delete, status
  FROM controle.log_carga ORDER BY id_carga;

\echo '--- SCD tipo 2: Ureia granel agora tem duas versões ---'
SELECT * FROM dw.vw_historico_produto WHERE codigo_sku = 'URE-450000-GR';

\echo '--- SCD tipo 1: razão social sobrescrita ---'
SELECT sk_cliente, razao_social, dt_carga, dt_atualizacao
  FROM dw.dim_cliente WHERE documento = '11.111.111/0001-01';

\echo '--- Venda nova aponta para a VERSÃO 2 do produto ---'
SELECT numero_pedido, produto, versao_produto, quantidade_t, preco_unitario_t, valor_liquido, valor_frete_rateado
  FROM dw.vw_vendas_detalhada WHERE numero_pedido = 'PV900001';

\echo '--- Vendas antigas da Ureia continuam na VERSÃO 1 ---'
SELECT versao_produto, count(*) AS itens
  FROM dw.vw_vendas_detalhada WHERE codigo_sku = 'URE-450000-GR'
 GROUP BY versao_produto ORDER BY 1;


\echo '================================================================'
\echo ' PARTE 4 - Trigger de proteção da fato'
\echo '================================================================'
\echo '--- Tentativa de apagar a fato manualmente (deve dar ERRO) ---'
\set ON_ERROR_STOP off
DELETE FROM dw.fato_vendas;
\set ON_ERROR_STOP on
SELECT count(*) AS linhas_na_fato_continuam FROM dw.fato_vendas;


\echo '================================================================'
\echo ' PARTE 5 - Conferência produção x homologação (reconciliação)'
\echo '================================================================'
SELECT
    (SELECT sum(valor_liquido) FROM dw.fato_vendas)                    AS receita_dw,
    (SELECT sum(valor_bruto - valor_desconto) FROM stg.vw_vendas)       AS receita_producao,
    (SELECT sum(valor_frete_rateado) FROM dw.fato_vendas)              AS frete_dw,
    (SELECT sum(valor_frete) FROM origem.pedido WHERE status = 'FATURADO') AS frete_producao;

\echo '--- Comparativo entre safras por categoria (LAG) ---'
SELECT * FROM dw.vw_comparativo_safras ORDER BY categoria, safra;

\echo '--- View materializada (resumo mensal), últimos meses ---'
SELECT ano_mes, categoria, sum(toneladas) AS toneladas, sum(receita_liquida) AS receita
  FROM dw.mv_resumo_mensal
 WHERE ano_mes >= '2026-09'
 GROUP BY ano_mes, categoria
 ORDER BY ano_mes, receita DESC;
