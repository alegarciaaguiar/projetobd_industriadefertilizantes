-- Criação dos bancos producao e homologacao
-- Rodar conectado no banco postgres (no pgAdmin, um comando de cada vez)

DROP DATABASE IF EXISTS homologacao;
DROP DATABASE IF EXISTS producao;

CREATE DATABASE producao;

CREATE DATABASE homologacao;
