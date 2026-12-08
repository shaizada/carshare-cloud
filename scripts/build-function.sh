#!/usr/bin/env bash
# Собирает functions/vision-inspection/function.zip вместе с зависимостями под Linux.
set -euo pipefail
cd "$(dirname "$0")/../functions/vision-inspection"
rm -rf build function.zip && mkdir build
pip install -r requirements.txt -t build --platform manylinux2014_x86_64 --only-binary=:all: --python-version 3.12
cp index.py build/
(cd build && zip -qr ../function.zip .)
echo "built $(pwd)/function.zip"
