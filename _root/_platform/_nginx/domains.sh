#!/usr/bin/env bash
# Print every product domain, one per line: the "domain" field of product.json files
# one or two levels below the project home (the same rule _terraform/domains.tf uses).
#
#   bash _root/_platform/_nginx/domains.sh
set -euo pipefail
PROJECT_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
cd "$PROJECT_HOME"
python3 - <<'PY'
import glob, json
seen = set()
for f in sorted(glob.glob("*/*/product.json") + glob.glob("*/*/*/product.json")):
    try:
        domain = json.load(open(f)).get("domain")
    except (OSError, ValueError):
        continue
    if domain and domain not in seen:
        seen.add(domain)
        print(domain)
PY
