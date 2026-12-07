#!/usr/bin/env bash
set -euo pipefail

# Parses tools.ruby from a mise.toml file using Python's stdlib tomllib.
# Prints the resolved Ruby version to stdout (or nothing if tools.ruby is absent).
#
# Usage: parse-mise-toml.sh [PATH_TO_MISE_TOML]

mise_file="${1:-mise.toml}"

if [ ! -f "$mise_file" ]; then
  echo "::error::mise.toml not found: $mise_file" >&2
  exit 1
fi

find_toml_python() {
  local candidate
  for candidate in python3 python; do
    if command -v "$candidate" >/dev/null 2>&1 && \
       "$candidate" -c 'import tomllib' >/dev/null 2>&1; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

if ! python_bin="$(find_toml_python)"; then
  echo "::error::Cannot parse $mise_file: Python 3.11+ with stdlib tomllib is required" >&2
  exit 1
fi

exec "$python_bin" - "$mise_file" <<'PY'
import sys
import tomllib

path = sys.argv[1]
try:
    with open(path, "rb") as fh:
        data = tomllib.load(fh)
except tomllib.TOMLDecodeError as exc:
    sys.stderr.write(f"::error::Failed to parse {path}: {exc}\n")
    sys.exit(1)

tools = data.get("tools")
if not isinstance(tools, dict):
    sys.exit(0)

ruby = tools.get("ruby")
if isinstance(ruby, list):
    ruby = ruby[0] if ruby else None
if isinstance(ruby, dict):
    ruby = ruby.get("version")

if isinstance(ruby, str):
    if ruby:
        print(ruby)
elif isinstance(ruby, (int, float)) and not isinstance(ruby, bool):
    print(ruby)
PY
