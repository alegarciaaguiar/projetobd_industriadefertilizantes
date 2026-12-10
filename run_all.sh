#!/usr/bin/env bash
# =============================================================================
# Cria os dois bancos do zero e executa a primeira carga do DW.
#
# Uso:
#   PGUSER=postgres PGPASSWORD=postgres ./run_all.sh
#
# Variáveis opcionais: PGHOST (padrão localhost), PGPORT (padrão 5432).
# Lembre de ajustar usuário/senha também em
# scripts/homologacao/01_conexao_producao.sql (USER MAPPING).
# =============================================================================
set -euo pipefail

export PGHOST="${PGHOST:-localhost}"
export PGPORT="${PGPORT:-5432}"
export PGUSER="${PGUSER:-postgres}"

DIR="$(cd "$(dirname "$0")/scripts" && pwd)"
PSQL="psql -X -q -v ON_ERROR_STOP=1"

echo ">> Criando bancos producao e homologacao"
$PSQL -d postgres -f "$DIR/00_criar_bancos.sql"

echo ">> Banco PRODUCAO: tabelas, triggers e dados"
$PSQL -d producao \
  -f "$DIR/producao/01_tabelas.sql" \
  -f "$DIR/producao/02_triggers.sql" \
  -f "$DIR/producao/03_dados.sql" > /dev/null

echo ">> Banco HOMOLOGACAO: conexao, dimensoes/fatos, views, triggers, procedures"
$PSQL -d homologacao \
  -f "$DIR/homologacao/01_conexao_producao.sql" \
  -f "$DIR/homologacao/02_dimensoes_fatos.sql" \
  -f "$DIR/homologacao/03_views_staging.sql" \
  -f "$DIR/homologacao/04_triggers.sql" \
  -f "$DIR/homologacao/05_views_analiticas.sql" \
  -f "$DIR/homologacao/06_procedures_carga.sql"

echo ">> Primeira carga do DW"
$PSQL -d homologacao -c "CALL dw.sp_carga_dw('COMPLETA');"

echo ">> Pronto! Validacao: psql -f scripts/testes/teste_carga_incremental.sql"
