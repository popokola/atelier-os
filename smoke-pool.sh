#!/bin/bash
set -euo pipefail
[[ $EUID = 0 ]]
systemctl is-active --quiet atelierpool.service
key="check-$(date +%s)-$$"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
hub(){ docker exec -e CODEX_THREAD_ID="$key-$1" atelier-hub atelier "${@:2}"; }
hub a wake > "$tmp/a" & first=$!
hub b wake > "$tmp/b" & second=$!
wait "$first"
wait "$second"
a=$(cat "$tmp/a")
b=$(cat "$tmp/b")
[[ $a != "$b" && "$a" == auto-* && "$b" == auto-* ]]
echo "Bureaux de test : $a $b"
hub a run bash -c 'echo a >/tmp/owner; id'
hub b run bash -c 'echo b >/tmp/owner; id'
[[ $(hub a run cat /tmp/owner) == a && $(hub b run cat /tmp/owner) == b ]]
for k in "$a" "$b"; do
    [[ $(docker inspect -f '{{.HostConfig.NanoCpus}} {{.HostConfig.CpuQuota}} {{.HostConfig.Memory}} {{.HostConfig.CgroupParent}}' "atelier-$k") == '0 0 0 atelierpool.slice' ]]
done
systemctl show atelierpool.slice -p MemoryHigh -p MemoryMax -p CPUWeight

await_audio(){
    local key=$1
    for attempt in {1..30}; do
        if systemctl is-active --quiet "atelier-audio-$key.service" &&
           docker exec -u browser -e HOME=/home/browser -e XDG_RUNTIME_DIR=/run/browser \
               -e PULSE_SERVER=unix:/run/browser/pulse/native "atelier-$key" \
               pactl get-sink-volume atelier_output >/dev/null 2>&1; then
            return
        fi
        sleep 1
    done
    journalctl -u "atelier-audio-setup-$key.service" -u "atelier-audio-$key.service" -n 25 --no-pager
    return 1
}
await_audio "$a"
await_audio "$b"

# The page title is observable through the independent child compositor.
# Input changes it only after clicking and typing in that particular page.
browser_test(){
    local key=$1 marker=$2 url
    url=$(python3 - "$marker" <<'PY'
import base64, sys
page = """<!doctype html><title>Atelier Ready MARKER</title>
<style>input{position:fixed;left:8px;top:8px;width:200px;height:60px}</style>
<input aria-label="Test" oninput="document.title='Atelier Input '+this.value">
""".replace('MARKER', sys.argv[1])
print('data:text/html;base64,' + base64.b64encode(page.encode()).decode())
PY
    )
    agentctl browser "$key" "$url"
    await_title "$key" "Atelier Ready $marker"
}
await_title(){
    local key=$1 title=$2
    for attempt in {1..30}; do
        if agentctl windows "$key" | python3 -c '
import json,sys
def walk(node):
    yield node
    for child in node.get("nodes", []) + node.get("floating_nodes", []):
        yield from walk(child)
ok = any("firefox" in (n.get("app_id") or "").lower() and n.get("visible")
         and sys.argv[1] in (n.get("name") or "") for n in walk(json.load(sys.stdin)))
sys.exit(not ok)
' "$title"; then return; fi
        sleep 1
    done
    agentctl doctor "$key" || true
    echo "Firefox ou titre introuvable : $title" >&2
    return 1
}
browser_test "$a" alpha & first=$!
browser_test "$b" beta & second=$!
wait "$first"
wait "$second"

# Hide one outer desktop. Its own Wayland seat must still accept input and render.
uid=$(id -u atelier)
sock=$(runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user show-environment | sed -n 's/^SWAYSOCK=//p')
desktop(){
    runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" SWAYSOCK="$sock" /opt/atelier/host/view "$@"
}
desktop close "$a"
[[ $(docker inspect -f '{{.State.Running}}' "atelier-$a") == true ]]
input_test(){
    local key=$1 marker=$2
    agentctl exec "$key" desk key F11
    sleep 1
    agentctl exec "$key" desk click 30 40
    agentctl exec "$key" desk type "$marker"
    await_title "$key" "Atelier Input $marker"
    timeout 12 agentctl exec "$key" desk shot - > "$tmp/$marker.png"
    python3 -c 'import sys; assert open(sys.argv[1], "rb").read(8)==b"\x89PNG\r\n\x1a\n"' "$tmp/$marker.png"
}
input_test "$a" alpha & first=$!
input_test "$b" beta & second=$!
wait "$first"
wait "$second"
desktop show "$a"
desktop zoom "$a"
desktop toggle "$a"
[[ $(hub a run cat /tmp/owner) == a && $(hub b run cat /tmp/owner) == b ]]
agentctl stop "$a"
if systemctl is-active --quiet "atelier-audio-$a.service"; then
    echo "Le relais audio a survécu à l’arrêt du bureau." >&2
    exit 1
fi
[[ $(hub a wake) == "$a" && $(hub a run cat /tmp/owner) == a ]]
await_audio "$a"
echo "Deux navigateurs, saisies indépendantes, captures, masquage et persistance vérifiés. Les bureaux de test sont conservés."
