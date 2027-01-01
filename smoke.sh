#!/bin/bash
set -euo pipefail
[[ $EUID == 0 ]]
for k in test-a test-b; do
 if docker inspect "atelier-$k" >/dev/null 2>&1; then echo "Nom déjà utilisé $k"; exit 1; fi
done
agentctl start test-a
agentctl start test-b
sleep 2
test_one(){
 local k=$1 x=$2
 agentctl exec "$k" sh -ec 'test "$(id -u)" = 0 && test ! -S /var/run/docker.sock'
 agentctl exec "$k" desk click "$x" 100
 agentctl exec "$k" desk type "echo $k > /tmp/target"
 agentctl exec "$k" desk key Return
 sleep 1
 test "$(agentctl exec "$k" cat /tmp/target)" = "$k"
 agentctl exec "$k" desk shot /tmp/test.png
 agentctl exec "$k" python3 -c 'from PIL import Image; Image.open("/tmp/test.png").verify()'
}
test_one test-a 120 & a=$!
test_one test-b 240 & b=$!
wait "$a";wait "$b"
agentctl browser test-a 'data:text/html,<body style="background:teal;color:white"><h1>Agent A</h1><input>'
agentctl browser test-b 'data:text/html,<body style="background:navy;color:white"><h1>Agent B</h1><input>'
echo 'Saisie et PNG OK. Vérifier visuellement les deux pages puis Super+F et Super+A. Pour arrêter : sudo agentctl stop test-a puis sudo agentctl stop test-b.'
