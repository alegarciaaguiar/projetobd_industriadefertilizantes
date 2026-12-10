# Projeto BD2 - Modelagem Dimensional (Indústria de Fertilizantes)

Trabalho da 2ª nota de Banco de Dados 2.

**Integrantes:** Alessandra Garcia e Cinthia Morais

## Sobre o projeto

Escolhemos a opção de modelagem dimensional entre bancos. O tema é a venda de fertilizantes (NPK, ureia, MAP, cloreto de potássio etc.) de uma indústria com clientes em várias regiões do Brasil.

Criamos dois bancos no PostgreSQL:

- **producao**: banco normal do sistema de vendas (clientes, produtos, pedidos, itens do pedido...)
- **homologacao**: só com as dimensões e a tabela fato

O banco de homologação lê os dados de produção usando a extensão `postgres_fdw`, e as views de staging deixam os dados no formato das dimensões. Depois a procedure `dw.sp_carga_dw()` copia tudo para as tabelas do DW.

## Modelo estrela

Fato: `fato_vendas` (cada linha é um item de pedido faturado)

Dimensões:
- `dim_tempo`: data, mês, ano e a safra agrícola (julho a junho)
- `dim_cliente`: cliente, tipo, cidade, estado e região
- `dim_produto`: produto, formulação NPK, categoria, embalagem e preço (guarda histórico, SCD tipo 2)
- `dim_vendedor`
- `dim_unidade`: unidade fabril que atendeu o pedido

Medidas da fato: quantidade em toneladas, valor bruto, desconto, valor líquido, frete rateado e dias para faturar.

## Assuntos da disciplina usados

- **Views**: views de staging (`stg`) que alimentam o DW e views de consulta (`dw.vw_...`), mais uma view materializada com o resumo mensal
- **Triggers**: no banco de produção, para atualizar a data de alteração dos registros; na homologação, para fazer o histórico de produto (SCD tipo 2) e atualizar a data de alteração das dimensões
- **Functions e Procedures**: uma function de carga para cada dimensão e para a fato, e a procedure `dw.sp_carga_dw()`, que faz a carga completa ou incremental e grava log na tabela `controle.log_carga`

## Como rodar

1. No banco `postgres`, rodar `scripts/00_criar_bancos.sql`
2. No banco `producao`, rodar na ordem:
   - `scripts/producao/01_tabelas.sql`
   - `scripts/producao/02_triggers.sql`
   - `scripts/producao/03_dados.sql`
3. No arquivo `scripts/homologacao/01_conexao_producao.sql`, trocar o usuário e a senha pelos do seu PostgreSQL
4. No banco `homologacao`, rodar os scripts da pasta `scripts/homologacao` na ordem (01 até 06)
5. Fazer a carga:

```sql
CALL dw.sp_carga_dw('COMPLETA');
```

Para carregar só o que mudou depois da última carga:

```sql
CALL dw.sp_carga_dw();
```

Algumas consultas para testar:

```sql
SELECT * FROM dw.vw_vendas_safra_regiao;
SELECT * FROM dw.vw_ranking_produtos_safra WHERE posicao <= 3;
SELECT * FROM dw.vw_historico_produto;
SELECT * FROM controle.log_carga;
```

O arquivo `scripts/testes/teste_carga_incremental.sql` altera dados em produção e roda a carga incremental para conferir se tudo foi atualizado no DW (precisa rodar pelo psql por causa do `\c`).
