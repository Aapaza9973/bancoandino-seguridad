#!/usr/bin/env bash
# =========================================================
# Aplica app/sql/orden.txt contra un SQL Server en Docker
#
# Uso: bash tools/aplicar-orden-sql.sh <contenedor> <sqlcmd> <sa_password> <audit_dir>
#
# Lo usan tools/verificar-ci-local.sh y el workflow. El orden y
# las exclusiones viven en app/sql/orden.txt; la cobertura de ese
# manifiesto la comprueba tools/verificar-orden-sql.sh.
# =========================================================
set -euo pipefail

CONTENEDOR="${1:?contenedor}"
SQLCMD_BIN="${2:?sqlcmd}"
SA_PASS="${3:?password de sa}"
AUDIT_DIR="${4:?carpeta de auditoria}"

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ORDEN="$RAIZ/app/sql/orden.txt"

while IFS= read -r linea; do
  archivo="${linea%$'\r'}"
  case "$archivo" in
    ''|'#'*) continue ;;
  esac
  echo "   $archivo"
  # MSYS2_ARG_CONV_EXCL evita que Git Bash convierta -S o -Q en rutas.
  MSYS2_ARG_CONV_EXCL='*' docker exec -i "$CONTENEDOR" "$SQLCMD_BIN" \
    -S localhost -U sa -P "$SA_PASS" -C -b -v AuditDir="$AUDIT_DIR" \
    < "$RAIZ/app/sql/$archivo" > /dev/null
done < "$ORDEN"
