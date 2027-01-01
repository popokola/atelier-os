#!/bin/bash
set -euo pipefail
[[ $EUID = 0 ]]
systemctl is-active --quiet atelierpool.service
key="check-$(date +%s)"
hub(){ docker exec -e CODEX_THREAD_ID="$key-$1" atelier-hub atelier "${@:2}"; }
a=$(hub a wake)
b=$(hub b wake)
[[ $a != "$b" && "$a" == auto-* && "$b" == auto-* ]]
hub a run bash -c 'echo a >/tmp/owner; id'
hub b run bash -c 'echo b >/tmp/owner; id'
[[ $(hub a run cat /tmp/owner) == a && $(hub b run cat /tmp/owner) == b ]]
hub a browser 'data:text/html,<h1>Agent A</h1>'
hub b browser 'data:text/html,<h1>Agent B</h1>'
sleep 5
hub a desk shot /tmp/a.png
hub b desk shot /tmp/b.png
hub a run test -s /tmp/a.png
hub b run test -s /tmp/b.png
agentctl stop "$a"
[[ $(hub a wake) == "$a" ]]
[[ $(hub a run cat /tmp/owner) == a ]]
hub a browser 'data:text/html,<h1>Agent A - reprise</h1>'
echo "Bureaux testés $a et $b. Contrôler les fenêtres dans TailRemote et la veille après 20 à 21 minutes."
