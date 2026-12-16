#!/usr/bin/env bash
# Ubuntu GNOME setup for a low-power laptop (HUAWEI MateBook X 2017).
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"

PKGS=(
  # Japanese input (Mozc on IBus, native to GNOME)
  ibus-mozc mozc-utils-gui
  # editors / dev
  gh sublime-text git neovim
  # Claude Desktop (--no-install-recommends below skips QEMU/OVMF, i.e. no Cowork VM)
  claude-desktop
  # terminal tools
  fzf zoxide eza bat ripgrep fd-find btop lazygit starship fastfetch wl-clipboard
  fonts-jetbrains-mono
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
sudo apt-get update
sudo apt-get install -y --no-install-recommends "${PKGS[@]}"

# OpenAI Codex CLI (official installer -> ~/.local/bin)
command -v codex >/dev/null || curl -fsSL https://chatgpt.com/codex/install.sh | sh

# Symlink configs
link() { mkdir -p "$(dirname "$2")"; [ -e "$2" ] && [ ! -L "$2" ] && mv "$2" "$2.bak"; ln -sfn "$1" "$2"; }
link "$DIR/config/nvim" "$HOME/.config/nvim"
link "$DIR/config/fontconfig" "$HOME/.config/fontconfig"   # JP glyphs for 、。
link "$DIR/config/starship.toml" "$HOME/.config/starship.toml"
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

echo "Done. Log out and log back in (GNOME) to apply input method and the No Sleep toggle."
echo "Manual step: to let Claude Desktop / Claude Code drive Chrome, install the \"Claude in Chrome\" extension"
echo "  from the Chrome Web Store (https://claude.ai/chrome) and sign in with the same account as Claude Desktop."
