#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source /etc/os-release
[[ $EUID = 0 && $ID = ubuntu && $VERSION_ID = 24.04 && $(uname -m) = x86_64 ]]
[[ -f /opt/atelier/.managed ]] || { echo 'Installation Atelier introuvable. Utiliser install.sh.'; exit 1; }
exec 9>/run/atelier-update.lock
flock -n 9
uid=$(id -u atelier)
asdesk(){ runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"; }
desk(){ asdesk systemctl --user "$@"; }
sway(){
    local sock
    sock=$(desk show-environment | sed -n 's/^SWAYSOCK=//p')
    [[ -S $sock ]] || { echo 'Socket Sway principal introuvable' >&2; return 1; }
    asdesk env "SWAYSOCK=$sock" swaymsg "$@"
}
backup_root=/var/backups/atelier
install -d -m700 "$backup_root"
files=(opt/atelier/host opt/atelier/.version opt/atelier/.image-revision etc/systemd/user/atelier-desktop.service)
restore(){
    local entry=$1
    [[ $entry =~ ^[0-9]{8}T[0-9]{6}Z-[a-zA-Z0-9]+$ ]] || return 1
    local backup="$backup_root/$entry"
    [[ -f $backup/config.tar && -f $backup/absent ]] || return 1
    desk stop atelier-desktop.service || true
    while IFS= read -r path; do rm -f -- "/$path"; done < "$backup/absent"
    tar -xf "$backup/config.tar" -C / || return 1
    if [[ -s $backup/image ]]; then docker tag "$(cat "$backup/image")" atelier:v4 || return 1; fi
    desk daemon-reload || return 1
    systemctl restart atelierpool.service || return 1
    sway reload || return 1
    if [[ -f /etc/systemd/user/atelier-desktop.service ]]; then desk start atelier-desktop.service; fi
}
if [[ ${1:-} == --rollback ]]; then
    [[ $# == 2 ]]
    restore "$2"
    exit
fi
[[ $# == 0 ]]
revision=$(bash host/image-revision)
version=$(cat /opt/atelier/.version 2>/dev/null || echo 3)
[[ $version == 3 || $version == 4 ]] || { echo "Version inconnue : $version"; exit 1; }
if [[ $version == 4 && -f /etc/systemd/user/atelier-desktop.service ]] &&
   cmp -s host/atelier-desktop.service /etc/systemd/user/atelier-desktop.service; then
    identical=true
    for path in host/{agentctl,pool,view,ready,nest,desktop,main.conf,child.conf,shortcuts.conf,control.py} image/{browser,terminal.ini} audio-agent.sh; do
        if ! cmp -s "$path" "/opt/atelier/host/${path##*/}"; then identical=false; break; fi
    done
    if "$identical" && [[ $(cat /opt/atelier/.image-revision 2>/dev/null || true) == "$revision" ]] && docker image inspect atelier:v4 >/dev/null 2>&1; then
        echo 'Atelier V4 est déjà à jour.'
        exit
    fi
fi
sway -t get_version >/dev/null
systemctl is-active --quiet atelierpool.service
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends python3-gi gir1.2-gtk-3.0 gir1.2-gtklayershell-0.1 adwaita-icon-theme
docker build --build-arg DESK_UID="$uid" -t atelier:v4-candidate image
backup=$(mktemp -d "$backup_root/$(date -u +%Y%m%dT%H%M%SZ)-XXXXXXXX")
present=()
touch "$backup/absent"
docker image inspect -f "{{.Id}}" atelier:v4 > "$backup/image" 2>/dev/null || true
for path in "${files[@]}"; do
    if [[ -e /$path ]]; then present+=("$path"); else echo "$path" >> "$backup/absent"; fi
done
# Record newly introduced files explicitly so rollback restores the previous tree.
for path in desktop control.py shortcuts.conf local.conf browser terminal.ini audio-agent.sh; do
    [[ -e /opt/atelier/host/$path ]] || echo "opt/atelier/host/$path" >> "$backup/absent"
done
tar -cf "$backup/config.tar" -C / "${present[@]}"
echo "Sauvegarde : ${backup##*/}"
trap 'code=$?; echo "Échec de la mise à jour, restauration" >&2; restore "${backup##*/}" || echo "Restauration à vérifier" >&2; exit "$code"' ERR
bash host/install-desktop
docker tag atelier:v4-candidate atelier:v4
# Validate before touching the running compositor. The validator uses the desktop account.
asdesk env WLR_BACKENDS=headless WLR_RENDERER=pixman sway -C -c /opt/atelier/host/main.conf
desk daemon-reload
systemctl restart atelierpool.service
sway reload
desk restart atelier-desktop.service
desk is-active --quiet atelier-desktop.service
systemctl is-active --quiet atelierpool.service
printf '%s\n' "$revision" > /opt/atelier/.image-revision
printf '4\n' > /opt/atelier/.version
trap - ERR
# Leave running desktops in place and schedule legacy audio provisioning.
agentctl audio all || echo 'Le démarrage du son sera retenté à la prochaine ouverture de Firefox.' >&2
echo "Atelier V4. Rollback : sudo bash update.sh --rollback ${backup##*/}"
