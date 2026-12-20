#!/usr/bin/env bash
# avionics installer. Readable on purpose: every step is printed as it runs.
#   ./install.sh            user-level install (packages, dotfiles, venv, shaders)
#   ./install.sh --system   also install the SDDM theme and PAM file (needs sudo)
set -euo pipefail
cd "$(dirname "$0")"
say() { printf '\n==> %s\n' "$*"; }
[ "$(id -u)" -ne 0 ] || { echo "run as your normal user, not root"; exit 1; }
SYSTEM=0; [ "${1:-}" = "--system" ] && SYSTEM=1
QS="$HOME/.config/quickshell"

say "1/6 packages (pacman)"
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' packages/pacman.txt)
sudo pacman -S --needed "${PKGS[@]}"

say "2/6 link dotfiles into \$HOME with GNU Stow (aborts on conflicts, never overwrites)"
stow --no-folding -t "$HOME" home

say "3/6 python venv for the OBS integration"
python -m venv "$QS/scripts/obs-venv"
"$QS/scripts/obs-venv/bin/pip" install -q -r "$QS/scripts/requirements.txt"

say "4/6 compile shaders"
sh "$QS/scripts/build-shaders.sh"

say "5/6 seed defaults and enable services"
mkdir -p "$HOME/.config/rice" "$HOME/Pictures/wallpapers"
cp -n "$HOME/.config/rice/theme.default.json" "$HOME/.config/rice/theme.json"
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon
# xfce4-notifyd would squat the notifications bus name; the shell provides its own daemon
systemctl --user mask xfce4-notifyd.service

say "6/6 system files"
if [ "$SYSTEM" -eq 1 ]; then
  sudo install -d /usr/share/sddm/themes/rice-sddm
  sudo cp -r home/.config/quickshell/sddm-theme/rice-sddm/. /usr/share/sddm/themes/rice-sddm/
  sudo touch /usr/share/sddm/themes/rice-sddm/theme.conf.user
  sudo chown "$USER" /usr/share/sddm/themes/rice-sddm/theme.conf.user
  sudo install -Dm644 system/etc/sddm.conf.d/10-rice-theme.conf /etc/sddm.conf.d/10-rice-theme.conf
  sudo install -Dm644 system/etc/pam.d/rice-lock /etc/pam.d/rice-lock
  sudo systemctl enable sddm
  echo "Optional: loosen the lockout as in system/etc/faillock.conf.example (edit /etc/security/faillock.conf by hand)."
else
  echo "skipped (run ./install.sh --system for the SDDM theme and the lock PAM service)"
fi

cat <<MSG

Done. Manual steps left:
  1. OBS screen recorder: Tools > WebSocket Server Settings, set a password, then
       install -m 600 /dev/null ~/.config/rice/obs-password && printf '%s' 'YOUR_PASSWORD' > ~/.config/rice/obs-password
  2. Put wallpapers in ~/Pictures/wallpapers
  3. Log out and back in; Quickshell starts from hyprland.lua
MSG
