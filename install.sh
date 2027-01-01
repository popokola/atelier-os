#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source /etc/os-release
[[ $EUID = 0 && $ID = ubuntu && $VERSION_ID = 24.04 && $(uname -m) = x86_64 ]] || { echo "Ubuntu Server 24.04 amd64, sudo requis"; exit 1; }
if [[ -f /opt/atelier/.managed ]]; then exec bash update.sh; fi
[[ -f tailremote.deb && -n ${1:-} ]] || { echo "Placer tailremote.deb ici et fournir son SHA256 officiel en argument"; exit 1; }
[[ $1 =~ ^[0-9a-fA-F]{64}$ ]]
echo "$1  tailremote.deb" | sha256sum -c -
if [[ ! -e /opt/atelier/.managed ]] && { id atelier &>/dev/null || [[ -e /opt/atelier || -e /usr/local/bin/agentctl ]]; }; then echo "Nom réservé occupé"; exit 1; fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl docker.io sway swaybg foot fonts-dejavu-core pipewire pipewire-pulse wireplumber dbus-user-session dbus-bin python3 python3-gi gir1.2-gtk-3.0 gir1.2-gtklayershell-0.1 adwaita-icon-theme
systemctl enable --now docker
[[ $(docker info --format '{{.CgroupDriver}}:{{.CgroupVersion}}') == systemd:2 ]] || { echo "Docker avec systemd et cgroup v2 requis"; exit 1; }
install -m644 host/atelierpool.slice /etc/systemd/system/
systemctl daemon-reload
systemctl start atelierpool.slice
systemctl add-wants multi-user.target atelierpool.slice
if ! command -v tailscale >/dev/null; then
 curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.noarmor.gpg -o /usr/share/keyrings/tailscale-archive-keyring.gpg
 echo "deb [signed-by=/usr/share/keyrings/tailscale-archive-keyring.gpg] https://pkgs.tailscale.com/stable/ubuntu noble main" >/etc/apt/sources.list.d/tailscale.list
 apt-get update
 apt-get install -y tailscale
fi
systemctl enable --now tailscaled
apt-get install -y ./tailremote.deb
install -d /opt/atelier/host
touch /opt/atelier/.managed
id atelier &>/dev/null || useradd -m -s /bin/bash atelier
uid=$(id -u atelier)
bash host/install-desktop
ln -sfn /opt/atelier/host/agentctl /usr/local/bin/agentctl
install -m644 host/atelier.service /etc/systemd/user/
docker build --build-arg DESK_UID="$uid" -t atelier:v4 image
install -m644 host/atelierpool.service /etc/systemd/system/
install -d -m700 /run/atelier-pool /var/lib/atelier-pool
echo 'd /run/atelier-pool 0700 root root -' >/etc/tmpfiles.d/atelier-pool.conf
systemctl daemon-reload
systemctl enable --now atelierpool.service
agentctl start hub
loginctl enable-linger atelier
systemctl start "user@$uid.service"
asdesk(){ runuser -u atelier -- env XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"; }
asdesk systemctl --user daemon-reload
asdesk systemctl --user enable atelier.service
if ! tailscale ip -4 >/dev/null 2>&1; then tailscale up; fi
asdesk systemctl --user start atelier.service
sleep 5
asdesk systemctl --user is-active atelier.service
agentctl status
bash host/image-revision > /opt/atelier/.image-revision
printf '4\n' > /opt/atelier/.version
