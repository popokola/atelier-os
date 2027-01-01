#!/bin/bash
# Non-mutating sample. Keep agent count, stream settings and workload comparable.
set -euo pipefail
seconds=${1:-30}
[[ $seconds =~ ^[1-9][0-9]?$ && $seconds -le 60 ]]
uid=$(id -u atelier)
asdesk(){ runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"; }
sample(){
    date -Is
    head -1 /proc/stat
    awk '/^(MemTotal|MemAvailable):/' /proc/meminfo
    df -h /var/lib/docker
    systemctl show atelierpool.slice -p CPUUsageNSec -p MemoryCurrent -p MemoryHigh -p MemoryMax -p CPUWeight
    asdesk systemctl --user show atelier.service atelier-desktop.service tailremote-host.service -p Id -p CPUUsageNSec -p MemoryCurrent || true
}
sample
sleep "$seconds"
sample
docker stats --no-stream
