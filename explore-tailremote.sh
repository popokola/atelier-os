#!/bin/bash
# Branche locale, sans publication et sans compilation.
set -euo pipefail
[[ $EUID != 0 ]] || { echo "Lancer sans sudo"; exit 1; }
command -v git >/dev/null
git clone --depth 1 https://github.com/LewisOrton/tailremote.git tailremote-atelier
cd tailremote-atelier
git switch -c atelier/agent-displays
git rev-parse HEAD
git grep -nEi 'create_output|virtual_output|virtual_display|select_display|switch_display|display_id|zwlr_virtual_pointer' -- linux shared | cut -c 1-180 | sed -n '1,100p' || true
