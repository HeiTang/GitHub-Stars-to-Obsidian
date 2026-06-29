#!/usr/bin/env bash
# 在三個 Linux 發行版跑 check.sh + bats，驗證跨平台
set -e
cd "$(dirname "$0")/.."

for distro in ubuntu alpine arch; do
  echo ""
  echo "===================="
  echo "  $distro"
  echo "===================="
  docker build -f docker/Dockerfile.$distro -t github-stars-to-obsidian:$distro .
  docker run --rm github-stars-to-obsidian:$distro
done
