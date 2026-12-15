
#!/usr/bin/env bash

# ============================================================
# rebless.sh
#
# Usage:
#   ./rebless.sh --dry-run failed_tests.txt
#   ./rebless.sh --apply failed_tests.txt
#
# GOLD and NIGHTLY must point directly to reg_tests/test_files.
#
# Supports:
#   - Standard regression tests
#   - laboratory tests
#   - Restart results (_rst)
#   - All *.norm result files
#
# Gold naming:
#   test.norm -> test.norm.gold
# ============================================================

set -euo pipefail

usage() {
    echo "Usage: $0 [--dry-run | --apply] failed_tests.txt"
    exit 1
}

[[ $# -eq 2 ]] || usage

MODE="$1"
FAILED_FILE="$2"

[[ "$MODE" == "--dry-run" || "$MODE" == "--apply" ]] || usage

[[ -f "$FAILED_FILE" ]] || {
    echo "ERROR: Cannot find failed-tests file: $FAILED_FILE"
    exit 1
}

read -r -p "GOLD test_files directory: " GOLD
read -r -p "NIGHTLY test_files directory: " NIGHTLY

GOLD="${GOLD%/}"
NIGHTLY="${NIGHTLY%/}"

for DIR in "$GOLD" "$NIGHTLY"; do
    [[ -d "$DIR" ]] || {
        echo "ERROR: Directory does not exist: $DIR"
        exit 1
    }
done

declare -A PROCESSED=()

COUNT=0
MISSING=0
TEST_COUNT=0

while IFS= read -r line; do

    if [[ "$line" =~ ^[[:space:]]*[0-9]+[[:space:]]+-[[:space:]]+([^[:space:]]+) ]]; then

        TEST="${BASH_REMATCH[1]}"

        [[ -n "${PROCESSED[$TEST]+x}" ]] && continue
        PROCESSED["$TEST"]=1

        ((TEST_COUNT+=1))

        echo
        echo "Test: $TEST"

        TEST_DIRS=()

        [[ -d "$NIGHTLY/$TEST" ]] &&
            TEST_DIRS+=("$NIGHTLY/$TEST")

        [[ -d "$NIGHTLY/laboratory/$TEST" ]] &&
            TEST_DIRS+=("$NIGHTLY/laboratory/$TEST")

        if [[ ${#TEST_DIRS[@]} -eq 0 ]]; then
            echo "  WARNING: No nightly result directory found"
            ((MISSING+=1))
            continue
        fi

        for TEST_DIR in "${TEST_DIRS[@]}"; do

            while IFS= read -r -d '' NIGHTLY_FILE; do

                RELATIVE="${NIGHTLY_FILE#"$NIGHTLY"/}"
                GOLD_FILE="$GOLD/$RELATIVE.gold"

                if [[ ! -f "$GOLD_FILE" ]]; then
                    echo "  WARNING: Missing gold file: $RELATIVE.gold"
                    ((MISSING+=1))
                    continue
                fi

                if [[ "$MODE" == "--dry-run" ]]; then
                    echo "  WOULD UPDATE: $RELATIVE.gold"
                else
                    echo "  Updating: $RELATIVE.gold"
                    cp -p "$NIGHTLY_FILE" "$GOLD_FILE"
                fi

                ((COUNT+=1))

            done < <(
                find "$TEST_DIR" -maxdepth 1 -type f -name '*.norm' -print0
            )

        done

    fi

done < "$FAILED_FILE"

echo
echo "================================"
echo "Re-blessing summary"
echo "================================"
echo "Mode:          $MODE"
echo "Failed tests:  $TEST_COUNT"
echo "Files found:   $COUNT"
echo "Missing files: $MISSING"
echo "================================"
