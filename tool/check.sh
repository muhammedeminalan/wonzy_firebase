#!/usr/bin/env bash
# Quality gate. Used locally and in CI.
#   bash tool/check.sh            all checks
#   bash tool/check.sh --fast     without tests
#   bash tool/check.sh --release  all checks and a publish dry run
set -uo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-}"
MIN_COVERAGE=90
FAILED=0

step() {
  local name="$1"
  shift
  printf '\n== %s\n' "$name"
  if "$@"; then
    printf 'ok: %s\n' "$name"
  else
    printf 'FAILED: %s\n' "$name" >&2
    FAILED=1
  fi
}

in_package() { (cd "$1" && shift && "$@"); }

coverage() {
  awk -F: -v min="$MIN_COVERAGE" -v package="$1" '
    /^SF:/ { skip = ($0 ~ /\.g\.dart$/) }
    /^LF:/ && !skip { found += $2 }
    /^LH:/ && !skip { hit += $2 }
    END {
      if (!found) { print package ": no coverage data"; exit 1 }
      percent = 100 * hit / found
      printf "%s: %.1f %% (minimum %d %%)\n", package, percent, min
      exit (percent < min)
    }' "$1/coverage/lcov.info"
}

# True when lib/ has more than comments, `library;`, imports and exports. Without code
# there is no coverage data, which would otherwise count as a failure.
has_code() {
  grep -rqvE --include='*.dart' \
    '^[[:space:]]*(//.*|library;|(import|export) .*;)?$' "$1/lib"
}

# A part cannot be imported. Only its first directive counts: a string in a library may
# contain the same words.
is_part() {
  awk '/^[[:space:]]*(\/\/.*)?$/ { next }
    { part = ($0 ~ /^part of /); exit }
    END { exit !part }' "$1"
}

# A library that no test imports is missing from the coverage data, so it would not lower
# the percentage. This extra test file imports every library of the package.
ALL_LIBRARIES=.dart_tool/all_libraries_test.dart
import_all_libraries() {
  local file package
  package="$(basename "$PWD")"
  rm -rf coverage # Results of earlier runs would be merged into the new ones.
  mkdir -p .dart_tool
  {
    find lib -name '*.dart' | sort | while read -r file; do
      is_part "$file" || echo "import 'package:$package/${file#lib/}';"
    done
    echo 'void main() {}'
  } > "$ALL_LIBRARIES"
}

flutter_tests() {
  import_all_libraries && flutter test --coverage test "$ALL_LIBRARIES"
}

pure_dart_tests() {
  import_all_libraries &&
    dart test --coverage=coverage test "$ALL_LIBRARIES" &&
    dart run coverage:format_coverage --lcov --in=coverage \
      --out=coverage/lcov.info --report-on=lib --check-ignore
}

step "dependencies" flutter pub get
step "format" dart format --output=none --set-exit-if-changed packages
step "analyze" flutter analyze --fatal-infos

for package in packages/*/; do
  package="${package%/}"
  [ -f "$package/pubspec.yaml" ] || continue

  if [ "$MODE" != "--fast" ]; then
    if grep -q 'sdk: flutter' "$package/pubspec.yaml"; then
      step "test $package" in_package "$package" flutter_tests
    else
      step "test $package" in_package "$package" pure_dart_tests
    fi
    if has_code "$package"; then
      step "coverage $package" coverage "$package"
    fi
  fi

  if [ "$MODE" = "--release" ]; then
    step "publish dry run $package" in_package "$package" dart pub publish --dry-run
  fi
done

if [ "$FAILED" -ne 0 ]; then
  printf '\nQuality gate: RED\n' >&2
  exit 1
fi
printf '\nQuality gate: GREEN\n'
