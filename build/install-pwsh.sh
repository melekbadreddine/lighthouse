#!/usr/bin/env bash
set -euo pipefail

version="7.6.11"

case "$(uname -m)" in
    x86_64)
        arch="x64"
        sha256="8c0150127a24e1d2058b725d205fde9c64217934f9ff7bb1b5e14ccc68a2d798"
        ;;
    aarch64|arm64)
        arch="arm64"
        sha256="92e565d57588b625d3f086b94101bc5b1250cc22d07f50b02b1f7313fee7ebb0"
        ;;
    *)
        echo "Unsupported architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

url="https://github.com/PowerShell/PowerShell/releases/download/v${version}/powershell-${version}-linux-${arch}.tar.gz"
temporary_archive="$(mktemp)"
trap 'rm -f "$temporary_archive"' EXIT

curl -fsSL "$url" -o "$temporary_archive"
echo "${sha256}  ${temporary_archive}" | sha256sum -c -

tool_cache="${RUNNER_TOOL_CACHE:-/tmp/lighthouse-tool-cache}"
destination="${tool_cache}/pwsh/${version}"
rm -rf "$destination"
mkdir -p "$destination"
tar -xzf "$temporary_archive" -C "$destination"
chmod +x "${destination}/pwsh"

if [ -n "${GITHUB_PATH:-}" ]; then
    echo "$destination" >> "$GITHUB_PATH"
fi

"${destination}/pwsh" -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'
