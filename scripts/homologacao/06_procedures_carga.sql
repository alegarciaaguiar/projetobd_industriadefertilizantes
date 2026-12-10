-- =============================================================================
-- BANCO: homologacao
-- 06_procedures_carga.sql - FUNCTIONS e PROCEDURE de carga (ETL)
--
-- Fluxo:  producao --(postgres_fdw)--> origem.* --(views stg)--> dw.*
--
--   CALL dw.sp_carga_dw('COMPLETA');     -- reprocessa tudo
--   CALL dw.sp_carga_dw();               -- incremental (só o que mudou)
-- =============================================================================


-- -----------------------------------------------------------------------------
-- FUNCTION: gera a dimensão tempo para um intervalo de datas
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_popular_dim_tempo(p_inicio DATE, p_fim DATE)
RETURNS INT
LANGUAGE plpgsql AS
$$
DECLARE
    v_linhas INT;
BEGIN
    INSERT INTO dw.dim_tempo
    SELECT
        to_char(d, 'YYYYMMDD')::INT,
        d,
        EXTRACT(YEAR    FROM d),
        CASE WHEN EXTRACT(MONTH FROM d) <= 6 THEN 1 ELSE 2 END,
        EXTRACT(QUARTER FROM d),
        EXTRACT(MONTH   FROM d),
        (ARRAY['Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho',
               'Agosto','Setembro','Outubro','Novembro','Dezembro'])[EXTRACT(MONTH FROM d)],
        to_char(d, 'YYYY-MM'),
        EXTRACT(DAY     FROM d),
        EXTRACT(ISODOW  FROM d),
        (ARRAY['Segunda','Terça','Quarta','Quinta','Sexta','Sábado','Domingo'])[EXTRACT(ISODOW FROM d)],
        EXTRACT(ISODOW FROM d) IN (6, 7),
        -- safra agrícola: julho a junho do ano seguinte
        CASE WHEN EXTRACT(MONTH FROM d) >= 7
             THEN to_char(d, 'YY') || '/' || to_char(d + INTERVAL '1 year', 'YY')
             ELSE to_char(d - INTERVAL '1 year', 'YY') || '/' || to_char(d, 'YY')
        END,
        CASE
            WHEN EXTRACT(MONTH FROM d) BETWEEN 7  AND 9  THEN 'Pré-plantio (compra de insumos)'
            WHEN EXTRACT(MONTH FROM d) BETWEEN 10 AND 12 THEN 'Plantio safra de verão'
            WHEN EXTRACT(MONTH FROM d) BETWEEN 1  AND 3  THEN 'Colheita / plantio safrinha'
            ELSE 'Entressafra'
        END
    FROM generate_series(p_inicio, p_fim, INTERVAL '1 day') AS g(d)
    ON CONFLICT (sk_tempo) DO NOTHING;

    GET DIAGNOSTICS v_linhas = ROW_COUNT;
    RETURN v_linhas;
END;
$$;


-- -----------------------------------------------------------------------------
-- FUNCTION: carga da dim_cliente (SCD tipo 1 = UPSERT)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_carga_dim_cliente()
RETURNS INT
LANGUAGE plpgsql AS
$$
DECLARE
    v_linhas INT;
BEGIN
    INSERT INTO dw.dim_cliente AS d (
        id_cliente_origem, razao_social, documento, tipo_documento, tipo_cliente,
        cidade, uf, estado, regiao, ativo)
    SELECT id_cliente_origem, razao_social, documento, tipo_documento, tipo_cliente,
           cidade, uf, estado, regiao, ativo
    FROM stg.vw_cliente
    ON CONFLICT (id_cliente_origem) DO UPDATE
       SET razao_social   = EXCLUDED.razao_social,
           documento      = EXCLUDED.documento,
           tipo_documento = EXCLUDED.tipo_documento,
           tipo_cliente   = EXCLUDED.tipo_cliente,
           cidade         = EXCLUDED.cidade,
           uf             = EXCLUDED.uf,
           estado         = EXCLUDED.estado,
           regiao         = EXCLUDED.regiao,
           ativo          = EXCLUDED.ativo
     -- só regrava se algo mudou de fato
     WHERE (d.razao_social, d.documento, d.tipo_cliente, d.cidade, d.uf, d.ativo)
           IS DISTINCT FROM
           (EXCLUDED.razao_social, EXCLUDED.documento, EXCLUDED.tipo_cliente,
            EXCLUDED.cidade, EXCLUDED.uf, EXCLUDED.ativo);

    GET DIAGNOSTICS v_linhas = ROW_COUNT;
    RETURN v_linhas;
END;
$$;


-- -----------------------------------------------------------------------------
-- FUNCTION: carga da dim_produto (SCD tipo 2)
-- O UPDATE abaixo parece um simples "sobrescrever", mas o trigger
-- trg_dim_produto_scd2 o transforma em "encerrar versão + criar nova".
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_carga_dim_produto()
RETURNS INT
LANGUAGE plpgsql AS
$$
DECLARE
    v_alterados INT;
    v_novos     INT;
BEGIN
    -- 1) produtos existentes que mudaram (age sobre a versão atual)
    UPDATE dw.dim_produto d
       SET codigo_sku    = s.codigo_sku,
           descricao     = s.descricao,
           formulacao    = s.formulacao,
           teor_n        = s.teor_n,
           teor_p        = s.teor_p,
           teor_k        = s.teor_k,
           categoria     = s.categoria,
           embalagem     = s.embalagem,
           preco_lista_t = s.preco_lista_t,
           ativo         = s.ativo
      FROM stg.vw_produto s
     WHERE d.id_produto_origem = s.id_produto_origem
       AND d.registro_atual
       AND (d.codigo_sku, d.descricao, d.formulacao, d.categoria,
            d.embalagem, d.preco_lista_t, d.ativo)
           IS DISTINCT FROM
           (s.codigo_sku, s.descricao, s.formulacao, s.categoria,
            s.embalagem, s.preco_lista_t, s.ativo);
    GET DIAGNOSTICS v_alterados = ROW_COUNT;

    -- 2) produtos novos (versão 1, vigente desde sempre)
    INSERT INTO dw.dim_produto (
        id_produto_origem, codigo_sku, descricao, formulacao,
        teor_n, teor_p, teor_k, categoria, embalagem, preco_lista_t, ativo)
    SELECT s.id_produto_origem, s.codigo_sku, s.descricao, s.formulacao,
           s.teor_n, s.teor_p, s.teor_k, s.categoria, s.embalagem, s.preco_lista_t, s.ativo
      FROM stg.vw_produto s
     WHERE NOT EXISTS (SELECT 1 FROM dw.dim_produto d
                        WHERE d.id_produto_origem = s.id_produto_origem);
    GET DIAGNOSTICS v_novos = ROW_COUNT;

    RETURN v_alterados + v_novos;
END;
$$;


-- -----------------------------------------------------------------------------
-- FUNCTION: carga da dim_vendedor (SCD tipo 1)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_carga_dim_vendedor()
RETURNS INT
LANGUAGE plpgsql AS
$$
DECLARE
    v_linhas INT;
BEGIN
    INSERT INTO dw.dim_vendedor AS d (
        id_vendedor_origem, nome, email, uf_atuacao, regiao_atuacao, ativo)
    SELECT id_vendedor_origem, nome, email, uf_atuacao, regiao_atuacao, ativo
      FROM stg.vw_vendedor
    ON CONFLICT (id_vendedor_origem) DO UPDATE
       SET nome           = EXCLUDED.nome,
           email          = EXCLUDED.email,
           uf_atuacao     = EXCLUDED.uf_atuacao,
           regiao_atuacao = EXCLUDED.regiao_atuacao,
           ativo          = EXCLUDED.ativo
     WHERE (d.nome, d.email, d.uf_atuacao, d.ativo)
           IS DISTINCT FROM
           (EXCLUDED.nome, EXCLUDED.email, EXCLUDED.uf_atuacao, EXCLUDED.ativo);

    GET DIAGNOSTICS v_linhas = ROW_COUNT;
    RETURN v_linhas;
END;
$$;


-- -----------------------------------------------------------------------------
-- FUNCTION: carga da dim_unidade (SCD tipo 1)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_carga_dim_unidade()
RETURNS INT
LANGUAGE plpgsql AS
$$
DECLARE
    v_linhas INT;
BEGIN
    INSERT INTO dw.dim_unidade AS d (id_unidade_origem, nome, cidade, uf, regiao)
    SELECT id_unidade_origem, nome, cidade, uf, regiao
      FROM stg.vw_unidade
    ON CONFLICT (id_unidade_origem) DO UPDATE
       SET nome   = EXCLUDED.nome,
           cidade = EXCLUDED.cidade,
           uf     = EXCLUDED.uf,
           regiao = EXCLUDED.regiao
     WHERE (d.nome, d.cidade, d.uf) IS DISTINCT FROM (EXCLUDED.nome, EXCLUDED.cidade, EXCLUDED.uf);

    GET DIAGNOSTICS v_linhas = ROW_COUNT;
    RETURN v_linhas;
END;
$$;


-- -----------------------------------------------------------------------------
-- FUNCTION: carga da fato_vendas
--   p_marca = NULL  -> processa todas as vendas
--   p_marca = data  -> só itens/pedidos alterados em produção depois dela
-- Retorna (linhas inseridas/atualizadas, linhas removidas).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_carga_fato_vendas(
    p_marca      TIMESTAMPTZ,
    OUT o_upsert INT,
    OUT o_delete INT)
LANGUAGE plpgsql AS
$$
BEGIN
    -- libera a escrita na fato (ver trigger trg_protege_fato_vendas);
    -- o "true" faz a liberação valer só até o fim desta transação
    PERFORM set_config('dw.carga_em_execucao', 'on', true);

    -- 1) Insere ou atualiza (UPSERT) as vendas, trocando chaves naturais
    --    pelas chaves substitutas (surrogate keys) das dimensões
    INSERT INTO dw.fato_vendas AS f (
        sk_tempo_pedido, sk_tempo_faturamento, sk_cliente, sk_produto,
        sk_vendedor, sk_unidade, numero_pedido, id_item_origem,
        quantidade_t, preco_unitario_t, valor_bruto, valor_desconto,
        valor_liquido, valor_frete_rateado, dias_para_faturar)
    SELECT
        v.sk_tempo_pedido,
        v.sk_tempo_faturamento,
        c.sk_cliente,
        p.sk_produto,
        COALESCE(ve.sk_vendedor, -1),        -- sem vendedor = membro "Não informado"
        u.sk_unidade,
        v.numero_pedido,
        v.id_item_origem,
        v.quantidade_t,
        v.preco_unitario_t,
        v.valor_bruto,
        v.valor_desconto,
        v.valor_liquido,
        COALESCE(v.valor_frete_rateado, 0),
        v.dias_para_faturar
    FROM stg.vw_vendas v
    JOIN dw.dim_cliente  c  ON c.id_cliente_origem = v.id_cliente
    -- SCD2: pega a versão do produto vigente na data do faturamento
    JOIN dw.dim_produto  p  ON p.id_produto_origem = v.id_produto
                           AND v.data_faturamento BETWEEN p.dt_inicio_vigencia AND p.dt_fim_vigencia
    JOIN dw.dim_unidade  u  ON u.id_unidade_origem = v.id_unidade
    LEFT JOIN dw.dim_vendedor ve ON ve.id_vendedor_origem = v.id_vendedor
    WHERE p_marca IS NULL OR v.atualizado_em > p_marca
    ON CONFLICT (id_item_origem) DO UPDATE
       SET sk_tempo_pedido      = EXCLUDED.sk_tempo_pedido,
           sk_tempo_faturamento = EXCLUDED.sk_tempo_faturamento,
           sk_cliente           = EXCLUDED.sk_cliente,
           sk_produto           = EXCLUDED.sk_produto,
           sk_vendedor          = EXCLUDED.sk_vendedor,
           sk_unidade           = EXCLUDED.sk_unidade,
           numero_pedido        = EXCLUDED.numero_pedido,
           quantidade_t         = EXCLUDED.quantidade_t,
           preco_unitario_t     = EXCLUDED.preco_unitario_t,
           valor_bruto          = EXCLUDED.valor_bruto,
           valor_desconto       = EXCLUDED.valor_desconto,
           valor_liquido        = EXCLUDED.valor_liquido,
           valor_frete_rateado  = EXCLUDED.valor_frete_rateado,
           dias_para_faturar    = EXCLUDED.dias_para_faturar,
           dt_carga             = now();
    GET DIAGNOSTICS o_upsert = ROW_COUNT;

    -- 2) Remove da fato o que deixou de ser venda faturada em produção
    --    (pedido cancelado, item excluído, pedido reaberto)
    DELETE FROM dw.fato_vendas f
     WHERE NOT EXISTS (SELECT 1 FROM stg.vw_vendas v
                        WHERE v.id_item_origem = f.id_item_origem);
    GET DIAGNOSTICS o_delete = ROW_COUNT;
END;
$$;


-- -----------------------------------------------------------------------------
-- PROCEDURE PRINCIPAL: orquestra a carga completa ou incremental
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE dw.sp_carga_dw(p_tipo VARCHAR DEFAULT 'INCREMENTAL')
LANGUAGE plpgsql AS
$$
DECLARE
    v_id_carga  INT;
    v_inicio    TIMESTAMPTZ := clock_timestamp();
    v_marca     TIMESTAMPTZ;
    v_tipo      VARCHAR(12) := upper(p_tipo);
    v_cli       INT;
    v_prod      INT;
    v_vend      INT;
    v_unid      INT;
    v_fato      RECORD;
BEGIN
    IF v_tipo NOT IN ('COMPLETA', 'INCREMENTAL') THEN
        RAISE EXCEPTION 'Tipo de carga inválido: %. Use COMPLETA ou INCREMENTAL.', p_tipo;
    END IF;

    -- marca d'água = início da última carga com sucesso
    IF v_tipo = 'INCREMENTAL' THEN
        SELECT max(inicio) INTO v_marca
          FROM controle.log_carga
         WHERE status = 'SUCESSO';
        IF v_marca IS NULL THEN
            v_tipo := 'COMPLETA';          -- primeira execução vira carga completa
        END IF;
    END IF;
    IF v_tipo = 'COMPLETA' THEN
        v_marca := NULL;
    END IF;

    INSERT INTO controle.log_carga (tipo_carga, inicio, marca_d_agua)
    VALUES (v_tipo, v_inicio, v_marca)
    RETURNING id_carga INTO v_id_carga;

    -- dimensões primeiro, fato por último (a fato depende das chaves delas)
    PERFORM dw.fn_popular_dim_tempo(DATE '2020-01-01',
                                    (date_trunc('year', current_date) + INTERVAL '2 years - 1 day')::DATE);
    v_cli  := dw.fn_carga_dim_cliente();
    v_prod := dw.fn_carga_dim_produto();
    v_vend := dw.fn_carga_dim_vendedor();
    v_unid := dw.fn_carga_dim_unidade();
    v_fato := dw.fn_carga_fato_vendas(v_marca);

    REFRESH MATERIALIZED VIEW dw.mv_resumo_mensal;

    UPDATE controle.log_carga
       SET fim                = clock_timestamp(),
           linhas_cliente     = v_cli,
           linhas_produto     = v_prod,
           linhas_vendedor    = v_vend,
           linhas_unidade     = v_unid,
           linhas_fato_upsert = v_fato.o_upsert,
           linhas_fato_delete = v_fato.o_delete,
           status             = 'SUCESSO'
     WHERE id_carga = v_id_carga;

    RAISE NOTICE 'Carga % concluída: clientes=%, produtos=%, vendedores=%, unidades=%, fato upsert=%, fato delete=%',
        v_tipo, v_cli, v_prod, v_vend, v_unid, v_fato.o_upsert, v_fato.o_delete;
END;
$$;
