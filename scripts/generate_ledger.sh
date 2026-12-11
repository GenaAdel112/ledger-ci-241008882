#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id="241008882"
high_value_limit=600

if [[ ! -d "$target_dir" ]]; then
  echo "Error: Directory '$target_dir' does not exist." >&2
  exit 1
fi

csv_files=("$target_dir"/*.csv)
if [[ ! -e "${csv_files[0]}" ]]; then
  echo "Error: No .csv files found in '$target_dir'." >&2
  exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx
declare -A cat_approved
declare -A cat_issues
declare -A categories

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount; do
    [[ -z "$tx_id" && -z "$category" && -z "$status" && -z "$amount" ]] && continue
    total_tx=$((total_tx + 1))
    categories["$category"]=1
    cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

    if [[ "$status" == "APPROVED" ]]; then
      approved_volume=$((approved_volume + amount))
      cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
    elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      total_issues=$((total_issues + 1))
      cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
    fi

    if (( amount > high_value_limit )); then
      high_value_tx=$((high_value_tx + 1))
    fi
  done < "$filepath"
done

cat << REPORT_EOF
# Payment Ledger Audit Report
-Maintainer ID: $maintainer_id
-Total Transactions: $total_tx
-Approved Volume: \$$approved_volume
-Flagged or Declined: $total_issues
-High-Value Transactions (>$high_value_limit): $high_value_tx

## Breakdown by Category
REPORT_EOF

for category in "${!categories[@]}"; do
  issues=${cat_issues["$category"]:-0}
  approved=${cat_approved["$category"]:-0}
  tx_count=${cat_tx["$category"]:-0}
  if (( issues > 0 )); then
    tag="[REVIEW]"
  else
    tag="[CLEAR]"
  fi
  echo "-$category: $tx_count transactions (\$$approved approved, $issues issues) $tag"
done | sort
CARD_NUMBER=4111-2222-3333-4444
