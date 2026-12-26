#!/usr/bin/env bash
# Compatibility wrapper: build and package the Release app locally.
set -euo pipefail
exec bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/local_ci.sh" --build-only "$@"
