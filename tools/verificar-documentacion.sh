#!/usr/bin/env bash
# =========================================================
# Verifica que los .md no conserven conteos viejos
#
# Falla si aparece un numero anterior de pruebas o scripts, y
# exige el conteo actual en los documentos que lo declaran.
# Lo usan el CI y el verificador local.
#
# Uso: bash tools/verificar-documentacion.sh
# =========================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fallas=0

# Conteos y rangos que ya no son ciertos. Se buscan como texto fijo.
obsoletos=(
  "32 pruebas"
  "32/32"
  "40 pruebas"
  "40/40"
  "RlsTests.cs\` (6)"
  "20 scripts"
  "veinte scripts"
  "01 a 20"
  "01→20"
)

for patron in "${obsoletos[@]}"; do
  while IFS= read -r hallazgo; do
    echo "FALLA: conteo obsoleto '$patron' en ${hallazgo#"$RAIZ/"}"
    fallas=$((fallas + 1))
  done < <(grep -rnF --include='*.md' -- "$patron" "$RAIZ" || true)
done

# Los documentos que declaran el total deben decir el vigente (41).
for doc in README.md INFORME.md MATRIZ-DE-PROTECCION.md; do
  if ! grep -qF "41 pruebas" "$RAIZ/$doc"; then
    echo "FALLA: $doc no declara las 41 pruebas."
    fallas=$((fallas + 1))
  fi
done
if ! grep -qF "41/41" "$RAIZ/DESARROLLO.md"; then
  echo "FALLA: DESARROLLO.md no declara 41/41."
  fallas=$((fallas + 1))
fi

if [[ $fallas -gt 0 ]]; then
  echo "Documentacion desactualizada ($fallas problema(s))."
  exit 1
fi

echo "Documentacion OK: sin conteos obsoletos y con 41 pruebas declaradas."
