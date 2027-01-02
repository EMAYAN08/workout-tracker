#!/usr/bin/env bash
set -euo pipefail

# Prefetches and checksum-verifies the official SFGiant v1.3.0 package & binaries
# using curl (IPv4 + HTTP/1.1 with retries) to avoid SwiftPM URLSession 60s timeouts
# against workers.dev on GitHub Actions macOS runners.

SFGIANT_VERSION="1.3.0"
SFGIANT_BASE_URL="https://sf-giant-releases.edwardsanchez.workers.dev/sf-giant/1.3.0/339941549be3"
SFGIANT_FW_SHA="0f45cb97e0d1df54d91d9fb400edfc859affabeb31bce4ef0d7e7206c63f87fd"
SFGIANT_BAKER_SHA="db03ef348c3bf0958f887376a49ebfb28610a6d57ed54fb30a3f4f7b32a463ed"

PKG_DIR="build/SFGiantPackage"
BIN_DIR="${PKG_DIR}/Binaries"

download_and_verify() {
  local filename="$1"
  local expected_sha="$2"
  local dest="$3"
  local url="${SFGIANT_BASE_URL}/${filename}"

  echo "Downloading ${filename} from ${url}..."
  if ! curl -4 --http1.1 --retry 5 --retry-delay 3 --retry-all-errors --connect-timeout 30 --max-time 300 -fSL "${url}" -o "${dest}"; then
    echo "IPv4 HTTP/1.1 failed for ${filename}; retrying with default transport..."
    curl --retry 5 --retry-delay 3 --retry-all-errors --connect-timeout 30 --max-time 300 -fSL "${url}" -o "${dest}"
  fi

  local actual_sha
  actual_sha="$(shasum -a 256 "${dest}" | awk '{print $1}')"
  if [ "${actual_sha}" != "${expected_sha}" ]; then
    echo "::error::SHA-256 mismatch for ${filename}: expected ${expected_sha}, got ${actual_sha}"
    exit 1
  fi
  echo "Verified ${filename} (SHA-256 OK)."
}

if [ -d "${BIN_DIR}/SFGiant.xcframework" ] && [ -d "${BIN_DIR}/SFGiantBaker.artifactbundle" ] && [ -f "${PKG_DIR}/Package.swift" ]; then
  echo "Using cached SFGiant ${SFGIANT_VERSION} package at ${PKG_DIR}."
else
  echo "Preparing SFGiant ${SFGIANT_VERSION} local package at ${PKG_DIR}..."
  rm -rf "${PKG_DIR}"
  mkdir -p "$(dirname "${PKG_DIR}")"
  git clone --depth 1 --branch "${SFGIANT_VERSION}" https://github.com/edwardsanchez/sf-giant "${PKG_DIR}"
  rm -rf "${PKG_DIR}/.git"
  mkdir -p "${BIN_DIR}"

  download_and_verify "SFGiant.zip" "${SFGIANT_FW_SHA}" "${BIN_DIR}/SFGiant.zip"
  unzip -q -o "${BIN_DIR}/SFGiant.zip" -d "${BIN_DIR}"
  rm -f "${BIN_DIR}/SFGiant.zip"

  download_and_verify "SFGiantBaker.zip" "${SFGIANT_BAKER_SHA}" "${BIN_DIR}/SFGiantBaker.zip"
  unzip -q -o "${BIN_DIR}/SFGiantBaker.zip" -d "${BIN_DIR}"
  rm -f "${BIN_DIR}/SFGiantBaker.zip"

  cat > "${PKG_DIR}/Package.swift" <<'SWIFT'
// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "SFGiant",
    platforms: [
        .iOS(.v17), .macCatalyst(.v17), .macOS(.v14), .tvOS(.v17), .watchOS(.v10), .visionOS(.v1)
    ],
    products: [
        .library(name: "SFGiant", targets: ["SFGiant"]),
        .plugin(name: "SFGiantBaker", targets: ["SFGiantBaker"])
    ],
    targets: [
        .binaryTarget(name: "SFGiant", path: "Binaries/SFGiant.xcframework"),
        .binaryTarget(name: "SFGiantBakerTools", path: "Binaries/SFGiantBaker.artifactbundle"),
        .plugin(name: "SFGiantBaker", capability: .buildTool(), dependencies: ["SFGiantBakerTools"])
    ]
)
SWIFT
fi

# Point the CI working copy of project.yml at the prefetched local SFGiant package
# before running XcodeGen so xcodebuild never stalls on remote binary downloads.
python3 - <<'PY'
from pathlib import Path

p = Path("project.yml")
text = p.read_text(encoding="utf-8")
old = """packages:
  SFGiant:
    url: https://github.com/edwardsanchez/sf-giant
    exactVersion: 1.3.0"""
new = """packages:
  SFGiant:
    path: build/SFGiantPackage"""
if old in text:
    p.write_text(text.replace(old, new, 1), encoding="utf-8")
    print("Patched CI working copy of project.yml to use local cached SFGiantPackage.")
elif new in text:
    print("project.yml already points to build/SFGiantPackage.")
else:
    raise SystemExit("ERROR: Expected SFGiant package block not found in project.yml")
PY
