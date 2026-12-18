#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec lua5.1 spec/run.lua
