#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Phase 1: Checking project structure..."
    local items=("batches" "scripts" "tests/sample_batches")

    for item in "${items[@]}"; do
        if [[ -d "$item" ]]; then
            echo "[PASS] Directory: $item"
        else
            echo "[FAIL] Missing directory: $item"
            ((failures++))
        fi
    done

    if [[ -f "tests/expected_output.txt" ]]; then
        echo "[PASS] Expected output file exists"
    else
        echo "[FAIL] Missing tests/expected_output.txt"
        ((failures++))
    fi
}

check_scripts() {
    echo "Phase 2: Checking scripts..."

    local script
    for script in scripts/*.sh; do
        if [[ ! -f "$script" ]]; then
            echo "[FAIL] No shell scripts found"
            ((failures++))
            continue
        fi

        local first_line
        first_line=$(head -n 1 "$script")

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] Shebang: $script"
        else
            echo "[FAIL] Invalid shebang: $script"
            ((failures++))
        fi

        if [[ -x "$script" ]]; then
            echo "[PASS] Executable: $script"
        else
            echo "[FAIL] Not executable: $script"
            ((failures++))
        fi

        if bash -n "$script"; then
            echo "[PASS] Syntax: $script"
        else
            echo "[FAIL] Syntax error: $script"
            ((failures++))
        fi
    done
}

check_secrets() {
    echo "Phase 3: Scanning for secrets..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Potential secret found"
        ((failures++))
    else
        echo "[PASS] No secrets found"
    fi
}

check_batches() {
    echo "Phase 4: Validating CSV batches..."

    local file
    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty CSV: $file"
            ((failures++))
            continue
        fi

        local tx_id category status amount extra
        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid columns in $file"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $file: $status"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount in $file: $amount"
                ((failures++))
            fi
        done < "$file"
    done
}

check_functional_test() {
    echo "Phase 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test"
    else
        echo "[FAIL] Functional test"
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
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
