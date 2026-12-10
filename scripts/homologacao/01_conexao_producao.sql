-- Acesso ao banco producao via postgres_fdw - banco homologacao
-- As tabelas de produção ficam disponíveis como tabelas estrangeiras no
-- schema "origem".

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

-- servidor apontando para o banco producao
CREATE SERVER IF NOT EXISTS srv_producao
    FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host 'localhost', port '5432', dbname 'producao');

-- trocar pelo usuario e senha do postgres
CREATE USER MAPPING IF NOT EXISTS FOR CURRENT_USER
    SERVER srv_producao
    OPTIONS (user 'postgres', password 'postgres');

-- Schemas do banco de homologação
CREATE SCHEMA IF NOT EXISTS origem;    -- tabelas estrangeiras (espelho de produção)
CREATE SCHEMA IF NOT EXISTS stg;       -- views de staging (limpeza e transformação)
CREATE SCHEMA IF NOT EXISTS dw;        -- dimensões e fatos (modelo estrela)
CREATE SCHEMA IF NOT EXISTS controle;  -- log das cargas


-- Importa as tabelas de produção para o schema origem
IMPORT FOREIGN SCHEMA public
    FROM SERVER srv_producao
    INTO origem;
