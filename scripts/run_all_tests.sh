
#!/usr/bin/env bash
set -uo pipefail

mkdir -p build/test-logs build/sim

total_tests=0
total_pass=0
total_fail=0
total_skip=0
run_errors=0

failed_modules=()
failed_cases=()
error_modules=()

if [[ -z "${TEST_TOPS:-}" ]]; then
    echo "ERROR: TEST_TOPS is not set"
    exit 1
fi

read -r -a tops <<< "$TEST_TOPS"

if ((${#tops[@]} == 0)); then
    echo "ERROR: TEST_TOPS is empty"
    exit 1
fi

for top in "${tops[@]}"; do
    log="build/test-logs/${top}.log"

    # Run silently; preserve the simulator's exit status.
    if make --no-print-directory test \
        TOPLEVEL="$top" \
        SIM_BUILD="build/sim/$top" \
        > "$log" 2>&1; then
        rc=0
    else
        rc=$?
    fi

    summary=$(grep -Eo \
        'TESTS=[0-9]+ PASS=[0-9]+ FAIL=[0-9]+ SKIP=[0-9]+' \
        "$log" | tail -n 1 || true)

    if [[ "$summary" =~ TESTS=([0-9]+)\ PASS=([0-9]+)\ FAIL=([0-9]+)\ SKIP=([0-9]+) ]]; then
        tests=${BASH_REMATCH[1]}
        pass=${BASH_REMATCH[2]}
        fail=${BASH_REMATCH[3]}
        skip=${BASH_REMATCH[4]}

        total_tests=$((total_tests + tests))
        total_pass=$((total_pass + pass))
        total_fail=$((total_fail + fail))
        total_skip=$((total_skip + skip))

        if ((fail > 0)); then
            failed_modules+=("$top ($fail)")
            while IFS= read -r line; do
                [[ -n "$line" ]] && failed_cases+=("$top: $line")
            done < <(
                grep -E 'test_[[:alnum:]_]+\.[[:alnum:]_]+.*(failed|FAIL)' \
                    "$log" || true
            )
        fi

        if ((rc != 0 && fail == 0)); then
            run_errors=$((run_errors + 1))
            error_modules+=("$top")
        fi
    else
        run_errors=$((run_errors + 1))
        error_modules+=("$top")
    fi
done

echo
echo "========== REGRESSION SUMMARY =========="
printf "TESTS:      %d\n" "$total_tests"
printf "PASS:       %d\n" "$total_pass"
printf "FAIL:       %d\n" "$total_fail"
printf "SKIP:       %d\n" "$total_skip"
printf "RUN ERRORS: %d\n" "$run_errors"

if ((${#failed_modules[@]})); then
    echo
    echo "FAILED MODULES:"
    printf '  - %s\n' "${failed_modules[@]}"
fi

if ((${#failed_cases[@]})); then
    echo
    echo "FAILED TEST CASES:"
    printf '  - %s\n' "${failed_cases[@]}"
fi

if ((${#error_modules[@]})); then
    echo
    echo "BUILD / SIMULATION ERRORS:"
    printf '  - %s\n' "${error_modules[@]}"
    echo
    echo "Inspect logs in build/test-logs/"
fi

echo
if ((total_fail > 0 || run_errors > 0)); then
    echo "RESULT: FAIL"
    exit 1
else
    echo "RESULT: PASS"
    exit 0
fi

