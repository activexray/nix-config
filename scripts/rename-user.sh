#!/usr/bin/env bash
# Rename a login account, then make SYSTEM the default for the next boot.
# Run as root from a text console, with the user logged out everywhere.
#
#   rename-user.sh OLD NEW SYSTEM
#
# To undo, swap the names and pass the previous system.
set -euo pipefail
old=${1:?old name} new=${2:?new name} system=${3:?system store path}
verb=${VERB:-boot} # the VM test uses "test"

die() { echo "STOP: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "run as root"
[ -x "$system/bin/switch-to-configuration" ] || die "$system is not a NixOS system"
getent passwd "$old" >/dev/null || die "no account named $old"
! getent passwd "$new" >/dev/null || die "$new already exists"
[ "$(getent passwd "$old" | cut -d: -f6)" = "/home/$old" ] || die "unexpected home for $old"
passwd -S root | grep -q '^root P' || die "root has no password; set one first"
# Undoing: the compatibility link is in the way
[ ! -L "/home/$new" ] || rm "/home/$new"
[ ! -e "/home/$new" ] || die "/home/$new already exists"

backup=/root/rename-backup-$(date +%Y%m%d-%H%M%S)
mkdir -m 700 "$backup"
cp -a /etc/passwd /etc/shadow /etc/group /etc/subuid /etc/subgid "$backup/"
cp -a /var/lib/nixos "$backup/var-lib-nixos"
echo "Account files saved in $backup"

echo "Ending all sessions of $old..."
loginctl terminate-user "$old" 2>/dev/null || true
for _ in $(seq 20); do pgrep -u "$old" >/dev/null || break; sleep 0.5; done
pkill -KILL -u "$old" || true
sleep 1
! pgrep -u "$old" >/dev/null || die "$old still has running processes"

# From here on, booting the old default system would recreate $old without a password
trap 'echo "FAILED after the account was renamed. DO NOT REBOOT. Fix the error above, or restore from $backup." >&2' ERR
usermod -l "$new" -d "/home/$new" -m "$old"
# NixOS remembers these by name; keep the same IDs
sed -i "s/\"$old\"/\"$new\"/g" /var/lib/nixos/auto-subuid-map /var/lib/nixos/uid-map
sed -i "s/^$old:/$new:/" /etc/subuid /etc/subgid

# Claude Code files its history under the project path
for d in "/home/$new/.claude/projects/-home-$old" "/home/$new/.claude/projects/-home-$old"-*; do
  [ -d "$d" ] || continue
  mv -nT "$d" "${d/-home-$old/-home-$new}"
done

[ "$verb" != boot ] || nix-env -p /nix/var/nix/profiles/system --set "$system"
"$system/bin/switch-to-configuration" "$verb"
echo "Done: $old is now $new. Reboot, then log in with the same password."
