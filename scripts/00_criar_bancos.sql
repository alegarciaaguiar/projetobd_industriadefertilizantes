-- =============================================================================
-- 00_criar_bancos.sql
-- Cria os dois bancos do projeto:
--   * producao    -> sistema transacional (OLTP) de vendas de fertilizantes
--   * homologacao -> modelagem dimensional (Data Warehouse: dimensões e fatos)
--
-- Executar conectado ao banco "postgres" (ou outro banco qualquer que não seja
-- um dos dois abaixo). No pgAdmin, rode cada comando separadamente, pois
-- CREATE DATABASE não pode rodar dentro de uma transação.
-- =============================================================================

DROP DATABASE IF EXISTS homologacao;
DROP DATABASE IF EXISTS producao;

CREATE DATABASE producao
    ENCODING 'UTF8'
    TEMPLATE template0;

CREATE DATABASE homologacao
    ENCODING 'UTF8'
    TEMPLATE template0;

COMMENT ON DATABASE producao    IS 'OLTP - pedidos de venda de fertilizantes';
COMMENT ON DATABASE homologacao IS 'DW - modelagem dimensional (estrela) das vendas';
