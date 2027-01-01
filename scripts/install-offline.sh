#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
sha256sum --strict -c SHA256SUMS
docker load -i images.tar
if [[ ${1:-} == --load-only ]]; then
  source scripts/common.sh
  verify_images
else
  exec scripts/install.sh --offline
fi
