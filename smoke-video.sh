#!/bin/bash
# Diagnose real playback in the selected Firefox without contacting a video site.
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID = 0 && $# = 1 ]] || { echo 'Usage : sudo bash smoke-video.sh NOM_AGENT' >&2; exit 2; }
key=$1
directory=$(agentctl exec "$key" mktemp -d /tmp/atelier-video.XXXXXXXX)
run_id=${directory##*.}
agentctl exec "$key" chmod 755 "$directory"
for file in atelier-av1.webm atelier-h264.mp4; do
    data=$(base64 -w0 "test-media/$file")
    agentctl exec "$key" bash -ec 'printf "%s" "$2" | base64 -d > "$1"; chmod 644 "$1"' video "$directory/$file" "$data"
done
html=$(sed "s/__RUN__/$run_id/g" test-media/playback.html)
agentctl exec "$key" bash -ec 'printf "%s" "$2" > "$1"; chmod 644 "$1"' video "$directory/index.html" "$html"
agentctl browser "$key" "file://$directory/index.html"
for attempt in {1..28}; do
    title=$(agentctl windows "$key" | python3 -c '
import sys, json
def walk(node):
    yield node
    for child in node.get("nodes", []) + node.get("floating_nodes", []):
        yield from walk(child)
prefix = "Atelier video " + sys.argv[1] + " "
print(next((n["name"].removeprefix(prefix) for n in walk(json.load(sys.stdin))
            if (n.get("name") or "").startswith(prefix) and "pending" not in n["name"]), ""))
' "$run_id")
    if [[ -n $title ]]; then
        printf '%s\n' "$title"
        [[ $title == *'AV1 OK'* && $title == *'H264 OK'* ]]
        exit
    fi
    sleep 1
done
agentctl doctor "$key" || true
echo 'La lecture locale n’a pas abouti dans le délai. Vérifier que l’onglet de test est actif.' >&2
exit 1
