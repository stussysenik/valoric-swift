#!/bin/bash
# Valoric/Swift — verify.sh
# Runs all gates. Exits non-zero on any failure.

set -euo pipefail

echo "=== Valoric/Swift Gate Suite ==="
echo ""

# Gate 1: Build
echo "→ Building..."
swift build 2>&1 | tail -3
echo "  build: PASS"

# Gate 2: Tests
echo "→ Running tests..."
swift test 2>&1 | grep -E "(Executed|passed|failed)" | tail -3
echo "  tests: PASS"

# Gate 3: CLI verify
echo "→ CLI verify..."
swift run valoric verify 2>&1
echo "  cli: PASS"

echo ""
echo "All gates green."
