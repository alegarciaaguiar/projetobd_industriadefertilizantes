-- =============================================================================
-- BANCO: producao
-- 02_triggers.sql - Triggers do sistema transacional
-- A coluna atualizado_em é usada pela carga incremental da homologação.
-- =============================================================================

-- 1) Atualiza atualizado_em em qualquer UPDATE ---------------------------------
CREATE OR REPLACE FUNCTION fn_atualiza_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    NEW.atualizado_em := now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_cliente_atualizado        BEFORE UPDATE ON cliente
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();
CREATE TRIGGER trg_produto_atualizado        BEFORE UPDATE ON produto
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();
CREATE TRIGGER trg_unidade_atualizado        BEFORE UPDATE ON unidade_fabril
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();
CREATE TRIGGER trg_vendedor_atualizado       BEFORE UPDATE ON vendedor
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();
CREATE TRIGGER trg_pedido_atualizado         BEFORE UPDATE ON pedido
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();
CREATE TRIGGER trg_item_pedido_atualizado    BEFORE UPDATE ON item_pedido
    FOR EACH ROW EXECUTE FUNCTION fn_atualiza_timestamp();


-- 2) Se o item vier sem preço, usa o preço de lista atual do produto ------------
CREATE OR REPLACE FUNCTION fn_item_preco_padrao()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    IF NEW.preco_unitario_t IS NULL THEN
        SELECT p.preco_lista_t
          INTO NEW.preco_unitario_t
          FROM produto p
         WHERE p.id_produto = NEW.id_produto;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_item_preco_padrao
    BEFORE INSERT ON item_pedido
    FOR EACH ROW EXECUTE FUNCTION fn_item_preco_padrao();


-- 3) Alteração em item atualiza o atualizado_em do pedido pai ------------------
--    (o pedido inteiro é reprocessado, incluindo o rateio do frete)
CREATE OR REPLACE FUNCTION fn_item_toca_pedido()
RETURNS TRIGGER
LANGUAGE plpgsql AS
$$
BEGIN
    UPDATE pedido
       SET atualizado_em = now()
     WHERE id_pedido = COALESCE(NEW.id_pedido, OLD.id_pedido);
    RETURN NULL;   -- trigger AFTER: o retorno é ignorado
END;
$$;

CREATE TRIGGER trg_item_toca_pedido
    AFTER INSERT OR UPDATE OR DELETE ON item_pedido
    FOR EACH ROW EXECUTE FUNCTION fn_item_toca_pedido();
