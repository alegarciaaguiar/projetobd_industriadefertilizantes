-- =============================================================================
-- BANCO: homologacao
-- 01_conexao_producao.sql - Ligação entre os dois bancos
--
-- No PostgreSQL um banco não enxerga as tabelas de outro diretamente. Usamos a
-- extensão postgres_fdw (Foreign Data Wrapper): ela cria, dentro do banco de
-- homologação, "tabelas estrangeiras" que apontam para as tabelas reais do
-- banco de produção. Ler origem.pedido aqui é, na prática, ler producao.pedido.
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

-- Servidor remoto = o próprio PostgreSQL local, banco "producao"
CREATE SERVER IF NOT EXISTS srv_producao
    FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host 'localhost', port '5432', dbname 'producao');

-- >>> ALTERE AQUI usuário e senha do seu PostgreSQL <<<
CREATE USER MAPPING IF NOT EXISTS FOR CURRENT_USER
    SERVER srv_producao
    OPTIONS (user 'postgres', password 'postgres');

-- Schemas do banco de homologação
CREATE SCHEMA IF NOT EXISTS origem;    -- tabelas estrangeiras (espelho de produção)
CREATE SCHEMA IF NOT EXISTS stg;       -- views de staging (limpeza e transformação)
CREATE SCHEMA IF NOT EXISTS dw;        -- dimensões e fatos (modelo estrela)
CREATE SCHEMA IF NOT EXISTS controle;  -- log das cargas

COMMENT ON SCHEMA origem   IS 'Tabelas estrangeiras (postgres_fdw) apontando para o banco producao';
COMMENT ON SCHEMA stg      IS 'Views de staging: transformam os dados de produção no formato dimensional';
COMMENT ON SCHEMA dw       IS 'Modelo dimensional: dimensões, fatos e views analíticas';
COMMENT ON SCHEMA controle IS 'Controle e auditoria das cargas';

-- Importa a estrutura de todas as tabelas de produção para o schema "origem"
IMPORT FOREIGN SCHEMA public
    FROM SERVER srv_producao
    INTO origem;
