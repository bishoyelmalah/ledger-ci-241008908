#!/usr/bin/env bash

failures=0
shopt -s nullglob

check_structure() {
    local dir
    for dir in batches scripts tests/sample_batches; do
        if [[ ! -d "$dir" ]]; then
            echo "Missing directory: $dir" >&2
            ((failures++))
        fi
    done
    if [[ ! -f tests/expected_output.txt ]]; then
        echo "Missing file: tests/expected_output.txt" >&2
        ((failures++))
    fi
}

check_scripts() {
    local script first_line
    for script in scripts/*.sh; do
        IFS= read -r first_line < "$script"
        if [[ "$first_line" != '#!/usr/bin/env bash' && "$first_line" != '#!/bin/bash' ]]; then
            echo "$script: invalid Bash shebang" >&2
            ((failures++))
        fi
        if [[ ! -x "$script" ]]; then
            echo "$script: missing execute permission" >&2
            ((failures++))
        fi
        if ! bash -n "$script"; then
            ((failures++))
        fi
    done
}

check_secrets() {
    local result
    # Print only the matching names so values stay out of CI logs.
    grep -rnE --exclude="check_ledger.sh" -o 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/ >&2
    result=$?
    if (( result != 1 )); then
        ((failures++))
    fi
}

check_batches() {
    local file row line tx_id category status amount extra
    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            echo "$file: empty CSV" >&2
            ((failures++))
            continue
        fi
        line=0
        while IFS= read -r row || [[ -n "$row" ]]; do
            ((line++))
            # Bash drops a final empty field, so also check the raw trailing comma.
            while IFS=, read -r tx_id category status amount extra; do
                if [[ -z "$tx_id" || -z "$category" || -n "$extra" || "$row" == *, ||
                      ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ||
                      ! "$amount" =~ ^[0-9]+$ ]]; then
                    echo "$file:$line: invalid CSV row" >&2
                    ((failures++))
                fi
            done <<< "$row"
        done < "$file"
    done
}

check_functional_test() {
    if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        ((failures++))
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
fi
echo "RESULT: $failures CHECK(S) FAILED!" >&2
exit 1
