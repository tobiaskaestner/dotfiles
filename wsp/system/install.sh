#!/usr/bin/env bash
# Install the system part of wsp. Run it once, and again after changes in this folder:
#   sudo ~/dotfiles/wsp/system/install.sh
# What it does:
#   1. /etc/fstab: the stick (label ws-build) at /wrk/z/builds instead of ws-b/out. Backup: /etc/fstab.before-wsp
#   2. creates /wrk/z/builds, not writable while the stick is not mounted
#   3. copies the units of this folder to /etc/systemd/system and starts wrk.target
set -euo pipefail
[[ $EUID = 0 && -n ${SUDO_USER:-} ]] || { echo "Run it with sudo"; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
builds=/wrk/z/builds
old=/wrk/z/ws-b/out
line="LABEL=ws-build $builds btrfs noauto,nofail,noatime,compress=zstd:1,x-systemd.device-timeout=5s 0 0"
home=$(getent passwd "$SUDO_USER" | cut -d: -f6)

mountpoint -q /wrk || { echo "/wrk is not mounted"; exit 1; }

# 1. fstab
if ! grep -qxF "$line" /etc/fstab; then
	[[ -e /etc/fstab.before-wsp ]] || cp -a /etc/fstab /etc/fstab.before-wsp
	new=$(mktemp)
	grep -vE '^LABEL=ws-build[[:space:]]' /etc/fstab > "$new" || true
	echo "$line" >> "$new"
	findmnt --verify --tab-file "$new" > /dev/null || { findmnt --verify --tab-file "$new"; echo "fstab not changed"; exit 1; }
	cat "$new" > /etc/fstab; rm "$new"
	echo "changed /etc/fstab"
fi

# The old mount in ws-b
unit=$(systemd-escape -p "$old")
systemctl stop "$unit.automount" "$unit.mount" 2>/dev/null || true
if [[ -d $old ]] && ! mountpoint -q "$old"; then rmdir "$old" && echo "removed $old"; fi

# 2. Mount folder: only root owns it, nobody can write
if ! mountpoint -q "$builds"; then
	mkdir -p "$builds"
	[[ -z $(ls -A "$builds") ]] || { echo "$builds is not empty, look at it first"; exit 1; }
	chown root:root "$builds"; chmod 0555 "$builds"
fi

# 3. Units
for f in wrk*.target wrk*.service wrk*.timer; do
	sed -e "s|@USER@|$SUDO_USER|; s|@HOME@|$home|; s|@UID@|$SUDO_UID|g" "$f" > "/etc/systemd/system/$f"
done
command -v restorecon > /dev/null && restorecon /etc/systemd/system/wrk* /etc/fstab
systemctl daemon-reload
# Run the monitor each time the stick is mounted, too
systemctl enable wrk-monitor.service
# The folder for temporary files is in use now: empty it only after the next restart
touch /run/wrk-tmp-clean.done
systemctl start wrk.target
systemctl --no-pager --lines=0 status wrk.target wrk-z-builds.mount wrk-monitor.timer | grep -E '●|○|×|Active' || true
findmnt "$builds" || echo "The stick is not mounted. Is it plugged in?"
