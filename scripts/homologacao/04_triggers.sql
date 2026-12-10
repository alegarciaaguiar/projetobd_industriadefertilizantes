-- =============================================================================
-- BANCO: homologacao
-- 04_triggers.sql - TRIGGERS do modelo dimensional
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1) SCD TIPO 2 AUTOMÁTICO NA DIM_PRODUTO
--
-- Quando a carga faz um UPDATE na versão atual de um produto e algum atributo
-- "histórico" mudou (preço de lista, embalagem ou categoria), o trigger:
--   a) INSERE uma nova versão com os valores novos (vigente a partir de hoje);
--   b) transforma o UPDATE original em "encerramento" da versão antiga
--      (registro_atual = false, dt_fim_vigencia = ontem), mantendo os valores
--      antigos intactos.
-- Se só mudou atributo não-histórico (descrição, ativo), sobrescreve (tipo 1).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_dim_produto_scd2()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    IF OLD.registro_atual
       AND NEW.registro_atual
       AND (NEW.preco_lista_t, NEW.embalagem, NEW.categoria)
           IS DISTINCT FROM
           (OLD.preco_lista_t, OLD.embalagem, OLD.categoria)
       AND OLD.dt_inicio_vigencia < current_date      -- 2 mudanças no mesmo dia = sobrescreve
    THEN
        -- a) nova versão
        INSERT INTO dw.dim_produto (
            id_produto_origem, codigo_sku, descricao, formulacao,
            teor_n, teor_p, teor_k, categoria, embalagem, preco_lista_t, ativo,
            versao, dt_inicio_vigencia, dt_fim_vigencia, registro_atual)
        VALUES (
            NEW.id_produto_origem, NEW.codigo_sku, NEW.descricao, NEW.formulacao,
            NEW.teor_n, NEW.teor_p, NEW.teor_k, NEW.categoria, NEW.embalagem,
            NEW.preco_lista_t, NEW.ativo,
            OLD.versao + 1, current_date, DATE '9999-12-31', TRUE);

        -- b) a linha antiga fica com os valores antigos, apenas encerrada
        OLD.registro_atual  := FALSE;
        OLD.dt_fim_vigencia := current_date - 1;
        RETURN OLD;
    END IF;

    RETURN NEW;   -- alteração do tipo 1 (ou versão já encerrada)
END;
$$;

CREATE TRIGGER trg_dim_produto_scd2
    BEFORE UPDATE ON dw.dim_produto
    FOR EACH ROW
    EXECUTE FUNCTION dw.fn_dim_produto_scd2();


-- -----------------------------------------------------------------------------
-- 2) DATA DE ATUALIZAÇÃO NAS DIMENSÕES TIPO 1
-- Registra quando a linha foi sobrescrita pela última vez. O WHEN evita
-- "atualizar" a data quando a carga regrava a linha sem mudar nada.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_dim_atualizacao()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    NEW.dt_atualizacao := now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_dim_cliente_atualizacao
    BEFORE UPDATE ON dw.dim_cliente
    FOR EACH ROW
    WHEN (OLD.* IS DISTINCT FROM NEW.*)
    EXECUTE FUNCTION dw.fn_dim_atualizacao();

CREATE TRIGGER trg_dim_vendedor_atualizacao
    BEFORE UPDATE ON dw.dim_vendedor
    FOR EACH ROW
    WHEN (OLD.* IS DISTINCT FROM NEW.*)
    EXECUTE FUNCTION dw.fn_dim_atualizacao();

CREATE TRIGGER trg_dim_unidade_atualizacao
    BEFORE UPDATE ON dw.dim_unidade
    FOR EACH ROW
    WHEN (OLD.* IS DISTINCT FROM NEW.*)
    EXECUTE FUNCTION dw.fn_dim_atualizacao();


-- -----------------------------------------------------------------------------
-- 3) PROTEÇÃO DA FATO
-- A fato só pode ser alterada pelas procedures de carga. Um DELETE/UPDATE
-- manual "por engano" é bloqueado. As procedures liberam a escrita
-- ligando a variável de sessão dw.carga_em_execucao.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION dw.fn_protege_fato()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    IF coalesce(current_setting('dw.carga_em_execucao', true), 'off') <> 'on' THEN
        RAISE EXCEPTION 'A tabela % só pode ser alterada pela procedure dw.sp_carga_dw()', TG_TABLE_NAME
            USING HINT = 'Execute: CALL dw.sp_carga_dw();';
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_protege_fato_vendas
    BEFORE INSERT OR UPDATE OR DELETE ON dw.fato_vendas
    FOR EACH STATEMENT
    EXECUTE FUNCTION dw.fn_protege_fato();
