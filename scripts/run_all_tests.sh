
#!/usr/bin/env bash
set -uo pipefail

mkdir -p build/test-logs build/sim

JOBS=${JOBS:-4}

if [[ ! "$JOBS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: JOBS must be a positive integer"
    exit 1
fi

if [[ -z "${TEST_TOPS:-}" ]]; then
    echo "ERROR: TEST_TOPS is not set"
    exit 1
fi

read -r -a tops <<< "$TEST_TOPS"

if ((${#tops[@]} == 0)); then
    echo "ERROR: TEST_TOPS is empty"
    exit 1
fi

total_tests=0
total_pass=0
total_fail=0
total_skip=0
run_errors=0

failed_modules=()
failed_cases=()
error_modules=()

declare -A rc_by_top

# Run tests in parallel batches.
for ((start=0; start<${#tops[@]}; start+=JOBS)); do

    pids=()
    batch_tops=()

    for ((i=start; i<start+JOBS && i<${#tops[@]}; i++)); do
        top=${tops[i]}
        log="build/test-logs/${top}.log"

        batch_tops+=("$top")

        make --no-print-directory test \
            TOPLEVEL="$top" \
            SIM_BUILD="build/sim/$top" \
            > "$log" 2>&1 &

        pids+=("$!")
    done

    # Wait for every test in this batch.
    for i in "${!pids[@]}"; do
        if wait "${pids[i]}"; then
            rc_by_top["${batch_tops[i]}"]=0
        else
            rc_by_top["${batch_tops[i]}"]=$?
        fi
    done
done

# Process logs after all simulations finish.
for top in "${tops[@]}"; do

    log="build/test-logs/${top}.log"
    rc=${rc_by_top[$top]}

    # Extract the last regression summary.
    summary=$(awk '
        /TESTS=[0-9]+ PASS=[0-9]+ FAIL=[0-9]+ SKIP=[0-9]+/ {
            for (i=1; i<=NF; i++)
                if ($i ~ /^TESTS=/)
                    tests=$i
                else if ($i ~ /^PASS=/)
                    pass=$i
                else if ($i ~ /^FAIL=/)
                    fail=$i
                else if ($i ~ /^SKIP=/)
                    skip=$i

            if (tests && pass && fail && skip)
                result=tests " " pass " " fail " " skip
        }
        END { print result }
    ' "$log")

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
            ((run_errors++))
            error_modules+=("$top")
        fi

    else
        ((run_errors++))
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
