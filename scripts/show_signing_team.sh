#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

ensure_identity
ensure_team
print_signing_context
