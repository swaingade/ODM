#!/usr/bin/env bash
# Read package source from the database into separate .pks and .pkb files.
# Usage, from the git root:
#   ./sync_from_prod.sh user@PROD ODM_DBA
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -lt 2 ]]; then
  echo "Usage: ./sync_from_prod.sh user@connect SCHEMA"
  echo "Example: ./sync_from_prod.sh odm_dba@PROD ODM_DBA"
  echo "Run from the git root, the folder that contains ODM_DBA."
  exit 1
fi

if ! command -v sqlplus >/dev/null 2>&1; then
  echo "sqlplus was not found on PATH."
  exit 1
fi

echo "Current folder: $(pwd)"
echo "Connect: $1"
echo "Schema:  $2"
echo "Password is prompted by sqlplus and is not saved."
echo "The extract only reads source. It does not compile production objects."

exec sqlplus -L "$1" @gen_spool_packages.sql "$2"
