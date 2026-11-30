#!/usr/bin/env bash
# =========================================================
# Verifica que app/sql/orden.txt cubra todos los scripts SQL
#
# Falla si algun .sql de app/sql no figura en el manifiesto ni
# en la lista de exclusiones, y si el manifiesto nombra un
# archivo que ya no existe. Lo usan el CI y el verificador local.
#
# Uso: bash tools/verificar-orden-sql.sh
# =========================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SQL_DIR="$RAIZ/app/sql"
ORDEN="$SQL_DIR/orden.txt"

# Scripts que no forman parte de la secuencia del CI y por que.
# Si se agrega un .sql nuevo, va al manifiesto o a esta lista.
EXCLUSIONES=(
  "04_tde.sql"                          # TDE manual sobre una instancia propia
  "07_backup_antes_de_actualizar.sql"   # respaldo previo a una actualizacion
  "08_rotar_password_demo.sql"          # rotacion de claves de laboratorio
  "09_bloqueo_intentos.sql"             # bloqueo por intentos, demo aparte
  "11_comparacion_cifrado.sql"          # comparacion de estrategias de cifrado
  "12_restauracion_prueba.sql"          # restauracion en la misma instancia
)

declarados=()
while IFS= read -r linea; do
  archivo="${linea%$'\r'}"
  case "$archivo" in
    ''|'#'*) continue ;;
  esac
  declarados+=("$archivo")
done < "$ORDEN"

fallas=0

# 1) Todo .sql del arbol debe estar declarado o excluido.
while IFS= read -r ruta; do
  rel="${ruta#"$SQL_DIR/"}"
  cubierto=0
  for declarado in "${declarados[@]}"; do
    if [[ "$declarado" == "$rel" ]]; then cubierto=1; break; fi
  done
  if [[ $cubierto -eq 0 ]]; then
    for excluido in "${EXCLUSIONES[@]}"; do
      if [[ "$excluido" == "$rel" ]]; then cubierto=1; break; fi
    done
  fi
  if [[ $cubierto -eq 0 ]]; then
    echo "FALLA: app/sql/$rel no figura en orden.txt ni en las exclusiones."
    fallas=$((fallas + 1))
  fi
done < <(find "$SQL_DIR" -type f -name '*.sql' | sort)

# 2) El manifiesto no debe nombrar archivos inexistentes.
for declarado in "${declarados[@]}"; do
  if [[ ! -f "$SQL_DIR/$declarado" ]]; then
    echo "FALLA: orden.txt nombra app/sql/$declarado, que no existe."
    fallas=$((fallas + 1))
  fi
done

if [[ $fallas -gt 0 ]]; then
  echo "Orden de scripts incompleto ($fallas problema(s))."
  exit 1
fi

echo "Orden OK: ${#declarados[@]} scripts en orden.txt y ${#EXCLUSIONES[@]} exclusiones declaradas."
