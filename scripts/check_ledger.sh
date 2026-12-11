#!/usr/bin/env bash

failures=0

check_structure() {
  local ok=1
  for dir in "batches" "scripts" "tests/sample_batches"; do
    if [[ ! -d "$dir" ]]; then
      echo "[FAIL] Missing directory: $dir" >&2
      ok=0
    fi
  done
  if [[ ! -f "tests/expected_output.txt" ]]; then
    echo "[FAIL] Missing file: tests/expected_output.txt" >&2
    ok=0
  fi
  if (( ok == 1 )); then
    echo "[PASS] Phase 1: Structure check passed."
  else
    failures=$((failures + 1))
  fi
}

check_scripts() {
  local ok=1
  for script in scripts/*.sh; do
    [[ -e "$script" ]] || continue
    local first_line
    first_line=$(head -n 1 "$script")
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      echo "[FAIL] Invalid shebang in $script" >&2
      ok=0
    fi
    if [[ ! -x "$script" ]]; then
      echo "[FAIL] Script not executable: $script" >&2
      ok=0
    fi
    if ! bash -n "$script"; then
      echo "[FAIL] Syntax error in $script" >&2
      ok=0
    fi
  done
  if (( ok == 1 )); then
    echo "[PASS] Phase 2: Script hygiene and syntax check passed."
  else
    failures=$((failures + 1))
  fi
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" "(CARD_NUMBER|CVV|SECRET_KEY)=" batches/ scripts/; then
    echo "[FAIL] Potential secret found in batches/ or scripts/." >&2
    failures=$((failures + 1))
  else
    echo "[PASS] Phase 3: Secret scan passed."
  fi
}

check_batches() {
  local ok=1
  for csv in batches/*.csv; do
    [[ -e "$csv" ]] || continue
    if [[ ! -s "$csv" ]]; then
      echo "[FAIL] Empty CSV file: $csv" >&2
      ok=0
      continue
    fi
    while IFS=, read -r tx_id category status amount extra; do
      [[ -z "$tx_id" && -z "$category" && -z "$status" && -z "$amount" && -z "$extra" ]] && continue
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "[FAIL] Invalid column count in $csv (tx_id=$tx_id)" >&2
        ok=0
      fi
      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] Invalid status '$status' in $csv" >&2
        ok=0
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] Invalid amount '$amount' in $csv" >&2
        ok=0
      fi
    done < "$csv"
  done
  if (( ok == 1 )); then
    echo "[PASS] Phase 4: CSV schema validation passed."
  else
    failures=$((failures + 1))
  fi
}

check_functional_test() {
  if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "[PASS] Phase 5: Functional test passed."
  else
    echo "[FAIL] Phase 5: Functional test diff mismatch." >&2
    failures=$((failures + 1))
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
