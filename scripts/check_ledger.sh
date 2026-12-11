#!/usr/bin/env bash

failures=0

pass() {
    echo "PASS: $1"
}

fail() {
    echo "FAIL: $1"
    ((failures++))
}

check_structure() {
    echo "=== 1. Structure Check ==="

    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            pass "Directory $dir exists"
        else
            fail "Directory $dir is missing"
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        pass "Expected output file exists"
    else
        fail "Expected output file is missing"
    fi
}

check_scripts() {
    echo "=== 2. Script Checks ==="

    for script in scripts/*.sh; do
        [[ -f "$script" ]] || continue

        if head -n 1 "$script" | grep -Eq '^#!/(usr/bin/env bash|bin/bash)$'; then
            pass "$script has a valid Bash shebang"
        else
            fail "$script has an invalid Bash shebang"
        fi

        if [[ -x "$script" ]]; then
            pass "$script is executable"
        else
            fail "$script is not executable"
        fi

        if bash -n "$script"; then
            pass "$script syntax is valid"
        else
            fail "$script has syntax errors"
        fi
    done
}

check_secrets() {
    echo "=== 3. Secret Scan ==="

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches scripts; then
        fail "Potential secret detected"
    else
        pass "No prohibited secret patterns found"
    fi
}

check_csv() {
    echo "=== 4. CSV Schema Check ==="

    shopt -s nullglob
    csv_files=(batches/*.csv)

    if [[ ${#csv_files[@]} -eq 0 ]]; then
        fail "No production CSV files found"
        return
    fi

    for file in "${csv_files[@]}"; do
        if [[ ! -s "$file" ]]; then
            fail "$file is empty"
            continue
        fi

        line_number=0
        csv_errors=0

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do
            ((line_number++))
            amount="${amount%$'\r'}"

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                fail "$file line $line_number has invalid columns"
                ((csv_errors++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$file line $line_number has invalid status"
                ((csv_errors++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( 10#$amount <= 0 )); then
                fail "$file line $line_number has invalid amount"
                ((csv_errors++))
            fi
        done < "$file"

        if (( csv_errors == 0 )); then
            pass "$file checked"
        else
            echo "CSV errors found in $file"
        fi
    done
}

check_functional() {
    echo "=== 5. Functional Test ==="

    if diff -u \
        <(./scripts/generate_ledger.sh tests/sample_batches | sed 's/\r$//') \
        <(sed 's/\r$//' tests/expected_output.txt); then
        pass "Generated report matches expected output"
    else
        fail "Generated report does not match expected output"
    fi
}
check_structure
check_scripts
check_secrets
check_csv
check_functional

echo
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
