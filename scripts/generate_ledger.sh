#!/bin/bash
target_dir="${1:-batches}"
maintainer_id="241008908"
high_value_limit=900

if [[ ! -d $target_dir ]]; then
    echo "Error: Directory '$target_dir' not found" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if (( ${#csv_files[@]} == 0 )); then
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

for file in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount || [[ -n $tx_id ]]; do
        (( total_tx++ ))
        (( cat_tx["$category"]++ ))

        if [[ $status == "APPROVED" ]]; then
            (( approved_volume += amount ))
            (( cat_approved["$category"] += amount ))
        fi

        if [[ $status == "FLAGGED" || $status == "DECLINED" ]]; then
            (( total_issues++ ))
            (( cat_issues["$category"]++ ))
        fi

        if (( amount > high_value_limit )); then
            (( high_value_tx++ ))
        fi
    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
printf '## Breakdown by Category'

for cat in "${!cat_tx[@]}"; do
    approved="${cat_approved["$cat"]:-0}"
    issues="${cat_issues["$cat"]:-0}"

    if (( issues > 0 )); then
        flag="[REVIEW]"
    else
        flag="[CLEAR]"
    fi

    echo "-$cat: ${cat_tx["$cat"]} transactions (\$$approved approved, $issues issues) $flag"
done | LC_ALL=C sort | while IFS= read -r line; do
    printf '\n%s' "$line"
done

CARD_NUMBER=4111-2222-3333-4444

