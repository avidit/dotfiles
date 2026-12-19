#!/usr/bin/env bash
# Bootstrap a fresh macOS machine from this dotfiles repo.
# Safe to re-run. Does not copy or restore any private keys or credentials.
#
# Usage: ./scripts/bootstrap-macos.sh [--skip-brew]
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BREWFILE="$DOTFILES/brewfile/.config/brewfile/Brewfile"
STOW_FOLDERS=(bash env git herdr-core tmux fish starship vim brewfile zsh ghostty)
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

SKIP_BREW=0
for arg in "$@"; do
  case "$arg" in
    --skip-brew) SKIP_BREW=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

log() { printf '\n==> %s\n' "$*"; }

# 1. Xcode command line tools (needed for git and Homebrew)
if ! xcode-select -p >/dev/null 2>&1; then
  log "Installing Xcode command line tools (finish the GUI prompt, then re-run)"
  xcode-select --install || true
  exit 0
fi

# 2. Homebrew
if ! command -v brew >/dev/null 2>&1; then
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  else
    log "Installing Homebrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
fi

# 3. Packages
if [ "$SKIP_BREW" -eq 0 ]; then
  log "Installing Homebrew packages"
  echo "This can take 15-30 minutes on a fresh machine. Homebrew updates itself and"
  echo "clones taps first, then installs packages. Some casks may ask for your password."
  # Casks often need admin rights. Ask once up front and keep the credential
  # alive for the duration of the run so installs don't stall on hidden prompts.
  if sudo -v; then
    ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) &
    SUDO_KEEPALIVE_PID=$!
    trap 'kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true' EXIT
  else
    echo "warn: no admin rights; some casks may fail to install" >&2
  fi
  # Mac App Store apps are intentionally not managed here; skip any `mas` lines.
  TMP_BREWFILE="$(mktemp -d)/Brewfile"
  grep -v '^mas ' "$BREWFILE" > "$TMP_BREWFILE"
  if ! brew bundle install --verbose --file "$TMP_BREWFILE"; then
    echo "Some packages failed to install. Entries still missing:" >&2
    brew bundle check --verbose --file "$TMP_BREWFILE" >&2 || true
    echo "Re-run: brew bundle install --verbose --file $BREWFILE" >&2
  fi
fi

# 4. Symlinks with stow (move conflicting real files aside first)
log "Linking dotfiles with stow"
command -v stow >/dev/null 2>&1 || brew install stow
mkdir -p "$HOME/.config/fish"
for pkg in "${STOW_FOLDERS[@]}"; do
  # `stow -n` reports conflicts as "existing target is not owned by stow: <path>"
  while IFS= read -r target; do
    [ -z "$target" ] && continue
    mkdir -p "$BACKUP_DIR/$(dirname "$target")"
    mv "$HOME/$target" "$BACKUP_DIR/$target"
    echo "Backed up existing ~/$target to $BACKUP_DIR"
  done < <(stow -n --target="$HOME" --dir="$DOTFILES" "$pkg" 2>&1 \
            | sed -n 's/.*existing target is not owned by stow: //p')
  stow --target="$HOME" --dir="$DOTFILES" "$pkg"
done

# 5. Fish as default shell, plus plugins
FISH="$(command -v fish || true)"
if [ -n "$FISH" ]; then
  grep -qF "$FISH" /etc/shells || echo "$FISH" | sudo tee -a /etc/shells >/dev/null
  if [ "$SHELL" != "$FISH" ]; then
    log "Setting fish as the default shell"
    chsh -s "$FISH" || echo "chsh failed; set the default shell manually if needed."
  fi
  log "Installing fisher and fish plugins"
  "$FISH" -c 'if not functions -q fisher
    curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source
    fisher install jorgebucaran/fisher
  end
  fisher update'
fi

# 6. macOS preferences (Dock, Finder, trackpad, screenshots)
if [ -x "$DOTFILES/macos/defaults.sh" ]; then
  log "Applying macOS preferences"
  "$DOTFILES/macos/defaults.sh" || echo "Some macOS settings could not be applied."
fi

# 7. Fresh SSH key (never copy private keys between machines). Git signing uses ~/.ssh/id_ed25519.pub.
if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
  log "Generating a new ed25519 SSH key"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  ssh-keygen -t ed25519 -C "$(whoami)@$(scutil --get LocalHostName)" -f "$HOME/.ssh/id_ed25519"
fi

cat <<'EOF'

Bootstrap finished. Manual follow-ups:
  1. Add ~/.ssh/id_ed25519.pub to GitHub as both an authentication key and a signing key.
  2. Update ~/.ssh/allowed_signers with the new public key (git ssh signing).
  3. Re-authenticate the CLIs you use (gh auth login, etc.).
  4. Recreate ~/.ssh/config host entries and add your new public key to those hosts.
  5. Sign in to your password manager, browser sync, VS Code settings sync and other apps.
EOF
