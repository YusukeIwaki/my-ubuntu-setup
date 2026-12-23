#!/usr/bin/env bash
# Ubuntu GNOME setup for a low-power laptop (HUAWEI MateBook X 2017).
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"

PKGS=(
  # Japanese input (Mozc on IBus, native to GNOME)
  ibus-mozc mozc-utils-gui
  # editors / dev
  gh sublime-text git neovim unzip
  # Claude Desktop (--no-install-recommends below skips QEMU/OVMF, i.e. no Cowork VM)
  claude-desktop
  # ChatGPT desktop app (Codex lives inside it; ~1.6GB installed)
  chatgpt
  # terminal: Ghostty instead of Ptyxis (Shift+Enter newline in Claude Code / Codex)
  ghostty
  # terminal tools
  fzf zoxide eza bat ripgrep fd-find btop lazygit starship fastfetch wl-clipboard
  fonts-jetbrains-mono
  # Docker (Ubuntu packages) + compose/buildx plugins
  docker.io docker-compose-v2 docker-buildx
)

# GitHub CLI official repo
if [ ! -f /etc/apt/sources.list.d/github-cli.list ]; then
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
fi
# Sublime Text official repo
if [ ! -f /etc/apt/sources.list.d/sublime-text.sources ]; then
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://download.sublimetext.com/sublimehq-pub.gpg | sudo tee /etc/apt/keyrings/sublimehq-pub.asc >/dev/null
  printf 'Types: deb\nURIs: https://download.sublimetext.com/\nSuites: apt/stable/\nSigned-By: /etc/apt/keyrings/sublimehq-pub.asc\n' | sudo tee /etc/apt/sources.list.d/sublime-text.sources >/dev/null
fi
# Claude Desktop official repo (https://code.claude.com/docs/ja/desktop-linux)
if [ ! -f /etc/apt/sources.list.d/claude-desktop.list ]; then
  key="$(mktemp)"
  curl -fsSLo "$key" https://downloads.claude.ai/claude-desktop/key.asc
  fpr="$(gpg --show-keys --with-colons "$key" | awk -F: '$1=="pub"{p=1} p&&$1=="fpr"{print $10; p=0}')"
  if [ "$fpr" != "31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE" ]; then
    echo "Claude Desktop signing key fingerprint mismatch: $fpr" >&2; rm -f "$key"; exit 1
  fi
  sudo install -m 644 "$key" /usr/share/keyrings/claude-desktop-archive-keyring.asc
  rm -f "$key"
  echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main" | sudo tee /etc/apt/sources.list.d/claude-desktop.list >/dev/null
fi
# ChatGPT / Codex desktop app official repo (https://developers.openai.com/codex/linux/linux-app)
# OpenAI only ships the key inside the .deb, so a copy is kept in config/system/
# (fingerprint 3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4). Same paths/content as the package's
# own postinst, so the package keeps managing the repo afterwards.
if [ ! -f /etc/apt/sources.list.d/chatgpt.sources ]; then
  sudo install -m 644 "$DIR/config/system/chatgpt-archive-keyring.gpg" /usr/share/keyrings/chatgpt-archive-keyring.gpg
  printf '%s\n' '### THIS FILE IS AUTOMATICALLY CONFIGURED ###' '# Remove it to opt out of automatic package updates.' \
    'X-Repolib-Name: ChatGPT' 'Types: deb' 'URIs: https://persistent.oaistatic.com/codex-app-prod/linux/deb' \
    'Suites: stable' 'Components: main' "Architectures: $(dpkg --print-architecture)" \
    'Signed-By: /usr/share/keyrings/chatgpt-archive-keyring.gpg' | sudo tee /etc/apt/sources.list.d/chatgpt.sources >/dev/null
fi
sudo apt-get update
sudo apt-get install -y --no-install-recommends "${PKGS[@]}"
# Drop Ubuntu's default terminal. apport-gtk depends on "gnome-terminal | x-terminal-emulator"
# and would pull gnome-terminal back in, so it goes too (apport itself stays).
sudo apt-get remove -y ptyxis apport-gtk
# Faster boot + 512MB RAM back: drop kdump (crash-dump capture). It reserved memory via
# crashkernel= and sat on the boot critical path (~1.3s). Only recommended by ubuntu-desktop.
if dpkg -l kdump-tools 2>/dev/null | grep -q '^ii'; then
  sudo apt-get purge -y kdump-tools makedumpfile crash kexec-tools libc6-dbg
  sudo update-grub
fi
# No snaps (App Center / firmware-updater not wanted): ~15 loop mounts and snapd services at boot.
# firefox is only the snap transitional deb (browser is Chrome). Pin keeps apt from pulling snapd back.
if command -v snap >/dev/null; then
  for s in $(snap list 2>/dev/null | awk 'NR>1 && $NF!="base" && $NF!="snapd" {print $1}'); do sudo snap remove --purge "$s"; done
  for s in $(snap list 2>/dev/null | awk 'NR>1 && $NF=="base" {print $1}'); do sudo snap remove --purge "$s"; done
  sudo apt-get purge -y snapd firefox
  rm -rf "$HOME/snap"
fi
sudo install -m 644 "$DIR/config/system/no-snap.pref" /etc/apt/preferences.d/no-snap.pref

# Docker without sudo: join the docker group (takes effect after re-login).
# Low-power: no always-on daemon; docker.socket starts dockerd on the first docker command.
sudo usermod -aG docker "$USER"
sudo systemctl disable --now docker.service containerd.service 2>/dev/null || true
sudo systemctl enable --now docker.socket

# OpenAI Codex CLI (official installer -> ~/.local/bin)
command -v codex >/dev/null || curl -fsSL https://chatgpt.com/codex/install.sh | sh

# Bun (official installer -> ~/.bun/bin, needs unzip). Always brought to the latest release.
export BUN_INSTALL="$HOME/.bun" PATH="$HOME/.bun/bin:$PATH"
if command -v bun >/dev/null; then bun upgrade; else curl -fsSL https://bun.sh/install | bash; fi

# Symlink configs
link() { mkdir -p "$(dirname "$2")"; [ -e "$2" ] && [ ! -L "$2" ] && mv "$2" "$2.bak"; ln -sfn "$1" "$2"; }
link "$DIR/config/nvim" "$HOME/.config/nvim"
link "$DIR/config/fontconfig" "$HOME/.config/fontconfig"   # JP glyphs for 、。
link "$DIR/config/starship.toml" "$HOME/.config/starship.toml"
link "$DIR/config/ghostty" "$HOME/.config/ghostty"
link "$DIR/config/xdg-terminals.list" "$HOME/.config/xdg-terminals.list"   # Ctrl+Alt+T -> Ghostty
link "$DIR/config/git/config" "$HOME/.config/git/config"   # git aliases (git graph)
link "$DIR/config/mozc-ibus_config.textproto" "$HOME/.config/mozc/ibus_config.textproto"
grep -q 'setup/config/bashrc' "$HOME/.bashrc" || echo '[ -f "$HOME/setup/config/bashrc" ] && . "$HOME/setup/config/bashrc"' >> "$HOME/.bashrc"

# Japanese input: IBus + Mozc only. On/off is handled inside Mozc (custom keymap):
#   Muhenkan = IME off (Mac Eisu), Henkan = IME on (Mac Kana), Shift+Space = toggle
im-config -n ibus
gsettings set org.gnome.desktop.input-sources sources "[('ibus', 'mozc-jp')]"
gsettings reset org.gnome.desktop.wm.keybindings switch-input-source
gsettings reset org.gnome.desktop.wm.keybindings switch-input-source-backward
python3 "$DIR/config/mozc/build-config.py" >/dev/null   # config/mozc/keymap.tsv -> config1.db
mkdir -p "$HOME/.config/mozc"
install -m 600 "$DIR/config/mozc/config1.db" "$HOME/.config/mozc/config1.db"
# IBus caches the engine layout; rebuild so Mozc uses the jp layout (not "default" = US)
ibus write-cache 2>/dev/null || true

# CapsLock -> Ctrl (GNOME + console/login screen)
gsettings set org.gnome.desktop.input-sources xkb-options "['ctrl:nocaps']"
sudo sed -i 's/^XKBOPTIONS=.*/XKBOPTIONS="ctrl:nocaps"/' /etc/default/keyboard
grep -q '^XKBOPTIONS=' /etc/default/keyboard || echo 'XKBOPTIONS="ctrl:nocaps"' | sudo tee -a /etc/default/keyboard >/dev/null
sudo setupcon -k 2>/dev/null || true

# Activities search (Super key) lists applications only: no files/calculator/settings-panel results
gsettings set org.gnome.desktop.search-providers disable-external true

# Dock: Ghostty in place of Ptyxis
python3 - <<'PY'
import ast, subprocess
cur = subprocess.run(['gsettings','get','org.gnome.shell','favorite-apps'],capture_output=True,text=True).stdout.strip()
lst = ast.literal_eval(cur.replace('@as ','')) if cur else []
g = 'com.mitchellh.ghostty.desktop'
new = [g if a == 'org.gnome.Ptyxis.desktop' else a for a in lst]
if g not in new: new.append(g)
if new != lst: subprocess.run(['gsettings','set','org.gnome.shell','favorite-apps',str(new)],check=True)
PY

# Key repeat: start after 250ms (GNOME default 500ms)
gsettings set org.gnome.desktop.peripherals.keyboard delay 250

# Top-bar "No Sleep" toggle (custom GNOME Shell extension)
for e in "$DIR"/config/gnome-extensions/*@setup.local; do
  link "$e" "$HOME/.local/share/gnome-shell/extensions/$(basename "$e")"
done
gsettings set org.gnome.shell disable-user-extensions false
python3 - <<'PY'
import ast, subprocess
cur = subprocess.run(['gsettings','get','org.gnome.shell','enabled-extensions'],capture_output=True,text=True).stdout.strip()
lst = ast.literal_eval(cur.replace('@as ','')) if cur else []
want = ['nosleep@setup.local', 'swipe-up-overview@setup.local']
if any(w not in lst for w in want):
    lst += [w for w in want if w not in lst]
    subprocess.run(['gsettings','set','org.gnome.shell','enabled-extensions',str(lst)],check=True)
PY

# User icon on the login / lock screen (AccountsService copies it to /var/lib/AccountsService/icons/)
busctl --system call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" \
  org.freedesktop.Accounts.User SetIconFile s "$DIR/config/YusukeIwaki.png" >/dev/null

# HUAWEI MateBook X (2017): enable all 4 speakers (kernel quirk not auto-applied)
if [ "$(cat /sys/class/dmi/id/product_name 2>/dev/null)" = "HUAWEI MateBook X" ]; then
  echo 'options snd-hda-intel model=huawei-mbx-stereo' | sudo tee /etc/modprobe.d/matebook-x-audio.conf >/dev/null
fi

# HUAWEI laptops: Fn lock on (F1-F12 without Fn; volume/brightness need Fn)
if [ -e /sys/devices/platform/huawei-wmi/fn_lock_state ]; then
  sudo install -m 644 "$DIR/config/system/99-huawei-fn-lock.rules" /etc/udev/rules.d/
  sudo udevadm control --reload
  echo 1 | sudo tee /sys/devices/platform/huawei-wmi/fn_lock_state >/dev/null
fi

echo "Done. Log out and log back in (GNOME) to apply input method, the No Sleep toggle and docker group."
echo "Manual step: to let Claude Desktop / Claude Code drive Chrome, install the \"Claude in Chrome\" extension"
echo "  from the Chrome Web Store (https://claude.ai/chrome) and sign in with the same account as Claude Desktop."
echo "Manual step: to let Codex (ChatGPT app) drive Chrome, open ChatGPT > Settings > Computer Use, pick Chrome"
echo "  (installs the plugin + native host), then install the \"ChatGPT\" extension it links to:"
echo "  https://chromewebstore.google.com/detail/chatgpt/hehggadaopoacecdllhhajmbjkdcmajg"
