#!/bin/bash
# Optional, per-agent playback into the Atelier host's PipeWire session.
set -euo pipefail
[[ $EUID = 0 && $# = 2 ]] || { echo 'Usage : sudo bash audio-agent.sh start|stop|status|test|test-host|test-browser NOM_AGENT' >&2; exit 2; }
op=$1
key=$2
[[ $key =~ ^[a-z][a-z0-9-]{0,20}$ && $key != hub ]] || { echo 'Nom de bureau invalide' >&2; exit 2; }
container=atelier-$key
unit=atelier-audio-$key.service
uid=$(id -u atelier)
asdesk(){ runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" "$@"; }
browser(){ docker exec -u browser -e HOME=/home/browser -e XDG_RUNTIME_DIR=/run/browser "$container" "$@"; }
pulse(){ browser env PULSE_SERVER=unix:/run/browser/pulse/native "$@"; }
tone(){
    python3 - "${1:-1}" <<'PYTONE'
import math, struct, sys, wave
frames = 48000 * int(sys.argv[1])
with wave.open(sys.stdout.buffer, "wb") as file:
    file.setparams((2, 2, 48000, frames, "NONE", "not compressed"))
    file.writeframes(b"".join(struct.pack("<hh", sample, sample) for sample in
        (int(2800 * min(i / 800, (frames-1-i) / 800, 1) * math.sin(i * 2 * math.pi * 440 / 48000))
         for i in range(frames))))
PYTONE
}
if [[ $op == test-host ]]; then
    tone | asdesk pw-play -
    exit
fi
if [[ $op == stop ]]; then
    systemctl stop "$unit"
    exit
fi
[[ $(docker inspect -f '{{.Config.Labels.atelier}} {{.State.Running}} {{.State.Paused}}' "$container") == "$key true false" ]] ||
    { echo 'Le bureau doit être actif et repris.' >&2; exit 1; }
case $op in
    start)
        exec 9>"/run/atelier-audio-$key.lock"
        flock -n 9
        if systemctl is-active --quiet "$unit"; then
            echo "Sortie audio déjà active pour $key."
            exit
        fi
        asdesk wpctl status
        if ! docker exec "$container" sh -c 'command -v pulseaudio && command -v parec' >/dev/null; then
            (
                flock -w 120 8
                docker exec "$container" apt-get update
                docker exec -e DEBIAN_FRONTEND=noninteractive "$container" apt-get install -y --no-install-recommends pulseaudio pulseaudio-utils
            ) 8>/run/atelier-audio-packages.lock
        fi
        if ! pulse pactl info >/dev/null 2>&1; then
            # Load only a private Unix listener and an output for this container.
            browser pulseaudio --daemonize=yes --exit-idle-time=-1 -n \
                -L module-native-protocol-unix \
                -L 'module-null-sink sink_name=atelier_output rate=48000 channels=2'
        fi
        pulse pactl list short sources | awk '$2 == "atelier_output.monitor" { found=1 } END { exit !found }'
        systemd-run --collect --unit="$unit" --property=Type=exec /bin/bash -o pipefail -c '
            docker exec -u browser -e HOME=/home/browser -e XDG_RUNTIME_DIR=/run/browser \
                -e PULSE_SERVER=unix:/run/browser/pulse/native "$1" \
                parec --device=atelier_output.monitor --file-format=au --rate=48000 --channels=2 --latency-msec=45 |
                runuser -u atelier -- env XDG_RUNTIME_DIR="$2" \
                    pw-play -
        ' atelier-audio "$container" "/run/user/$uid"
        sleep 1
        if ! systemctl is-active --quiet "$unit"; then
            journalctl -u "$unit" -n 25 --no-pager >&2
            exit 1
        fi
        echo 'Relais démarré. Quitter et rouvrir Firefox si son processus était déjà actif.'
        ;;
    status)
        systemctl --no-pager status "$unit" || true
        pulse pactl list short sink-inputs
        browser bash -c '
            pid=$(pgrep -o -x firefox-esr || true)
            if [[ -n $pid ]]; then
                printf "Firefox PID %s\n" "$pid"
                tr "\0" "\n" </proc/"$pid"/environ | grep -E "^PULSE_(SERVER|SINK)=" || true
            fi
        '
        ;;
    test)
        systemctl is-active --quiet "$unit"
        tone | docker exec -i -u browser -e HOME=/home/browser -e XDG_RUNTIME_DIR=/run/browser \
            -e PULSE_SERVER=unix:/run/browser/pulse/native "$container" paplay --device=atelier_output
        ;;
    test-browser)
        systemctl is-active --quiet "$unit"
        script_dir=$(cd "$(dirname "$0")" && pwd)
        # Reusing a process would retain its previous audio environment.
        if browser pgrep -x firefox-esr >/dev/null; then
            echo 'Quitter complètement Firefox dans ce bureau avant ce test.' >&2
            exit 1
        fi
        directory=$(docker exec "$container" mktemp -d /tmp/atelier-audio.XXXXXXXX)
        tone 4 | docker exec -i "$container" bash -ec '
            chmod 755 "$1"; cat > "$1/bip.wav"; chmod 644 "$1/bip.wav"
        ' audio-test "$directory"
        docker exec -i "$container" bash -ec 'cat > "$1/index.html"; chmod 644 "$1/index.html"' \
            audio-test "$directory" < "$script_dir/test-media/audio.html"
        docker exec -d "$container" bash -c "$(cat "$script_dir/image/browser")" browser "file://$directory/index.html"
        echo 'Dans Firefox, cliquer sur Jouer le bip dans la page Test du son Firefox.'
        ;;
    *) echo 'Action inconnue' >&2; exit 2 ;;
esac
