#!/usr/bin/env bash

MAINTAINER_ID="232008506"
HIGH_VALUE_LIMIT=800

target_dir="${1:-batches}"

if [[ ! -d "$target_dir" ]]; then
    echo "Error: Directory not found: $target_dir" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if [[ ${#csv_files[@]} -eq 0 ]]; then
    echo "Error: No CSV files found in $target_dir" >&2
    exit 1
fi

total_transactions=0
approved_volume=0
issues=0
high_value_count=0

declare -A category_transactions
declare -A category_approved
declare -A category_issues

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        amount="${amount%$'\r'}"
        [[ -z "$tx_id" ]] && continue

        ((total_transactions++))

        category_transactions["$category"]=$(( ${category_transactions["$category"]:-0} + 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            category_approved["$category"]=$(( ${category_approved["$category"]:-0} + amount ))
        else
            ((issues++))
            category_issues["$category"]=$(( ${category_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > HIGH_VALUE_LIMIT )); then
            ((high_value_count++))
        fi
    done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total_transactions"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value_count"
echo
echo "## Breakdown by Category"

for category in "${!category_transactions[@]}"; do
    count="${category_transactions[$category]}"
    approved="${category_approved[$category]:-0}"
    category_issue="${category_issues[$category]:-0}"

    if (( category_issue > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $category_issue issues) [$label]"
done | sort
CARD_NUMBER=TEST-FAKE-NOT-REAL