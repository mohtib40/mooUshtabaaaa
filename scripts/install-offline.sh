#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
lock
sha256sum --strict -c SHA256SUMS
docker load -i images.tar
if [[ ${1:-} == --load-only ]]; then
  verify_images
else
  exec scripts/install.sh --offline
fi
