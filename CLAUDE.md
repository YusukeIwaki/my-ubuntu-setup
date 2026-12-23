# このPCのセットアップ（~/setup）

## マシン
- HUAWEI MateBook X（2017 初代）、BIOS 1.03、i5-7200U / 8GB / Intel HD 620、Ubuntu 26.04
- 低消費電力CPU。重い・リッチな環境は入れない（アニメーション重視のWM、LazyVim 等は不要）
- 電車や歩きながら Claude Code を使うことが多い

## 方針（ユーザーの希望）
- **デスクトップは標準の Ubuntu GNOME**。Omarchy/Sway/Hyprland などのタイル型WMは不慣れなので使わない（一度試して撤回済み）
- カスタマイズは GNOME の上に足す形で行う（gsettings、小さな自作拡張、CLIツール）
- 同じ設定を再現できるよう、変更は必ず `install.sh` と `config/` に反映する（`config/` から `~/.config` 等へシンボリックリンク）
- VS Code は不要
- Web アプリは Chromebook のように Chrome の PWA として入れる（例: Microsoft Teams）。Chrome のポリシーで強制インストールすると「組織によって管理」と表示されるので使わず、Chrome 上で手動インストールする（install.sh では再現しない）

## 構成
- `install.sh` — 何度でも実行可能なセットアップスクリプト（apt、公式リポジトリ追加、設定リンク、gsettings）
- 入れるもの: `gh`（GitHub 公式 apt リポジトリ）、`codex`（`curl -fsSL https://chatgpt.com/codex/install.sh | sh` を使う。npm は使わない）、Sublime Text（公式 apt リポジトリ）、Claude Desktop（公式 apt リポジトリ `downloads.claude.ai/claude-desktop`、鍵の指紋を検証してから登録。`--no-install-recommends` なので Cowork 用の QEMU/OVMF は入れていない）、ChatGPT デスクトップアプリ（= Codex のデスクトップアプリ。Codex はこの中に統合されている。パッケージ名 `chatgpt`、公式 apt リポジトリ `persistent.oaistatic.com/codex-app-prod/linux/deb`。署名鍵は公式 .deb の postinst に埋め込まれているだけで配布 URL がないため `config/system/chatgpt-archive-keyring.gpg` に保存してある。リポジトリのファイル名・内容はパッケージの postinst が書くものと同一にしてあり、以後はパッケージ側が管理する）、Bun（公式インストーラ `curl -fsSL https://bun.sh/install | bash` で `~/.bun/bin` へ。導入済みなら `bun upgrade` で毎回最新にする。PATH は `config/bashrc`）、neovim（プラグインなしの最小設定）、fzf / zoxide / eza / bat / ripgrep / fd / btop / lazygit / starship / fastfetch / wl-clipboard
- **Docker**: Ubuntu 公式 apt の `docker.io` + `docker-compose-v2` + `docker-buildx`（Docker 社のリポジトリは使わない）。ユーザーを `docker` グループに入れて sudo なしで `docker compose` を使う（反映は再ログイン後）。省電力のためデーモンは常駐させず `docker.service`/`containerd.service` は disable、`docker.socket` だけ enable（最初の docker コマンドで起動）。そのため `restart: always` のコンテナも起動時には自動で立ち上がらない
- Claude から Chrome を操作するには Chrome 拡張「Claude in Chrome」を手動で入れて同じアカウントでサインインする（install.sh では再現せず、最後に案内を表示するだけ）
- Codex から Chrome を操作するには、ChatGPT アプリの 設定 > Computer Use で Chrome を選び（プラグインと native messaging host `~/.config/google-chrome/NativeMessagingHosts/` がアプリによって入る）、Chrome ウェブストアの拡張「ChatGPT」（ID `hehggadaopoacecdllhhajmbjkdcmajg`）を手動で入れる（install.sh では再現せず、最後に案内を表示するだけ）
- **端末は Ghostty**（Ubuntu 公式 apt の `ghostty`）。標準の Ptyxis は削除済み。理由: Ptyxis（VTE）は kitty keyboard protocol 非対応で Shift+Enter が Enter と同じ `\r` になり、Claude Code / Codex で改行できない
  - `apport-gtk` は `gnome-terminal | x-terminal-emulator` に依存しており、Ptyxis だけ消すと gnome-terminal が入ってくるので一緒に削除している（apport 本体は残す）
  - 設定は `config/ghostty/config`（GNOME がライトでも常にダーク = Adwaita Dark）。Ctrl+Alt+T 等は `xdg-terminal-exec` 経由なので `config/xdg-terminals.list` で Ghostty を指定。ドックの Ptyxis も Ghostty に置き換え
- `config/git/config` → `~/.config/git/config`（git のエイリアス。`git graph` = `log --graph --oneline --decorate`。全ブランチは `git graph --all`）。`~/.gitconfig` は gh の認証設定が書き込むので管理しない
- ログイン画面・ロック画面のユーザーアイコンは `config/YusukeIwaki.png`。AccountsService の D-Bus `SetIconFile` で設定する（sudo 不要。`/var/lib/AccountsService/icons/<ユーザー名>` にコピーされるので、画像を差し替えたら install.sh を再実行）
- `config/bashrc` — エイリアス等。**zoxide の初期化は必ず最後**（starship より後。前にあると zoxide が警告を出す）

## キーボード・日本語入力
- ランチャーは GNOME 標準（Super 単体）。検索結果は**アプリだけ**にしてある（`search-providers disable-external=true`）。Super+Space への割り当ては不要と言われた
- キーリピート開始は 250ms（GNOME 既定の半分）
- 物理配列は JP。**CapsLock → Ctrl**（入れ替えではなくリマップ。`ctrl:nocaps`、GNOME と /etc/default/keyboard の両方）
- 日本語入力は **ibus-mozc のみ**（入力ソースは `('ibus','mozc-jp')` ひとつ）。fcitx5 は使わない。Google 日本語入力は Linux 版がないので Mozc
- Mac/Chromebook 風: **無変換 = IME オフ（英数）、変換 = IME オン（かな）、Shift+Space = 切り替え**
  - Mozc のカスタムキーマップで実現: `config/mozc/keymap.tsv` → `config/mozc/build-config.py` で `config1.db` を生成 → `~/.config/mozc/` にコピー → `pkill mozc_server; ibus restart`
  - GNOME Shell 拡張でキーを奪う方式は IBus が先にキーを取るため動かなかった。GNOME のキーバインドでやらないこと
  - `config/mozc-ibus_config.textproto`: `layout: "jp"`、`active_on_launch: True`
  - この設定を変えたら `ibus write-cache; ibus restart` が必要（IBus が配列をキャッシュしており、`default` のままだと GNOME では US 配列になる）
- 句読点「、。」が中央に表示される問題（英語ロケールで中国語フォントが選ばれる）は `config/fontconfig/fonts.conf` で JP フォント優先にして解決済み

## スリープ無効化トグル
- 自作 GNOME 拡張 `config/gnome-extensions/nosleep@setup.local`（GNOME Shell 50）
- トップバーのアイコン: 通常は **zzz**、無効化中は**オレンジのコーヒーカップ**（`icons/*-symbolic.svg`、自作）
- ON の間は画面ロック・画面オフ・サスペンド・**蓋を閉じた時のサスペンド**をすべて止める（logind の inhibit と gnome-session の Inhibit を使用）。ログアウトで自動解除
- 他のトグルは不要
- 拡張の変更は再ログインしないと反映されない（Wayland）

## トラックパッド
- ナチュラルスクロールは **OFF のまま**（2本指スクロールの向きは変えたくない）
- 3本指で**上**にスワイプでウインドウ一覧（アクティビティ）。GNOME はジェスチャーの向きを natural-scroll と連動させるので、自作拡張 `config/gnome-extensions/swipe-up-overview@setup.local` でアクティビティのジェスチャーだけ向きを反転している

## ハードウェア固有の対処
- スピーカー: 4スピーカーのうち一部しか鳴らない問題 → `/etc/modprobe.d/matebook-x-audio.conf` に `options snd-hda-intel model=huawei-mbx-stereo`（再起動後に動作確認済み）
- Fn ロック ON: F1〜F12 は Fn なしで使え、音量・輝度などは Fn を押したときだけ（huawei-wmi の `fn_lock_state=1`、udev ルール `config/system/99-huawei-fn-lock.rules` で起動時に設定）
- Wi-Fi（Intel 8265）: 問題なし。省電力は ON のまま

## 起動時間
- 内訳（2026-12 計測、`systemd-analyze`）: firmware 1.5s + loader 4.8s + kernel 0.8s + initrd ~3s（表示上は29sだが大半は LUKS パスワード入力待ち）+ userspace ~12s。ログイン後デスクトップ表示まで約3.5s
- **kdump-tools を削除**（`crashkernel=` で RAM 512MB を予約し、起動のクリティカルパスに 1.3s 乗っていた）
- **snap を全削除**（App Center・firmware-updater は不要と確認済み）。起動時の約15個の loop マウントと snapd 系サービスがなくなる。`firefox` は snap への移行用ダミー deb なので一緒に削除（ブラウザは Chrome）。`config/system/no-snap.pref`（→ `/etc/apt/preferences.d/`）で snapd を apt から再導入させない。今後 snap でしか配布されないアプリは入れない方針
- 試して見送ったもの: dracut の hostonly 化（initrd が 45→41MB と1割しか縮まず効果が薄い。フォールバックの initrd もないので不要なリスクは取らない）、LUKS の argon2id のコスト削減（解錠 ~1.2s だが安全性とのトレードオフなのでそのまま）
