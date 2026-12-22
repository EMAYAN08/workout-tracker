#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "error: xcodegen is not installed. Install with: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate --spec "${REPO_ROOT}/project.yml" --project "${REPO_ROOT}"
echo "Generated ${REPO_ROOT}/TrackHit.xcodeproj"
