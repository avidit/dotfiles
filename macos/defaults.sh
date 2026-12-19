#!/usr/bin/env bash
# macOS preferences, captured from a working machine on 2026-12-19.
# Only values that differ from the macOS defaults are listed.
# Safe to re-run. Managed Macs may override some keys (the script keeps going if a write fails).
#
# Usage: ./macos/defaults.sh [--no-restart]
set -uo pipefail

RESTART=1
[ "${1:-}" = "--no-restart" ] && RESTART=0

# Override with SCREENSHOT_DIR=/some/path when running the script.
SCREENSHOT_DIR="${SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"

# Run `defaults write`; warn instead of aborting when a key is locked or the domain is missing.
w() { defaults write "$@" 2>/dev/null || echo "warn: could not write: $*" >&2; }

osascript -e 'tell application "System Preferences" to quit' 2>/dev/null || true
osascript -e 'tell application "System Settings" to quit' 2>/dev/null || true

### Appearance, keyboard, mouse -------------------------------------------------
w NSGlobalDomain AppleInterfaceStyle -string Dark
w NSGlobalDomain AppleShowAllExtensions -bool true
w NSGlobalDomain AppleKeyboardUIMode -int 1
w NSGlobalDomain AppleMiniaturizeOnDoubleClick -bool false
w NSGlobalDomain AppleEnableSwipeNavigateWithScrolls -bool false
w NSGlobalDomain com.apple.swipescrolldirection -bool false   # natural scrolling off

# Text substitutions
w NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
w NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
w NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false

### Trackpad (built-in and Bluetooth) --------------------------------------------
for domain in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
  w "$domain" Clicking -bool false                 # tap to click off
  w "$domain" Dragging -bool false
  w "$domain" DragLock -bool false
  w "$domain" TrackpadThreeFingerDrag -bool false
  w "$domain" TrackpadCornerSecondaryClick -int 0
  w "$domain" TrackpadRightClick -bool true
  w "$domain" TrackpadHandResting -bool true
done

### Dock -------------------------------------------------------------------------
w com.apple.dock autohide -bool true
w com.apple.dock autohide-time-modifier -float 0              # no hide/show animation
w com.apple.dock tilesize -int 58
w com.apple.dock largesize -int 16
w com.apple.dock magnification -bool false
w com.apple.dock mineffect -string scale
w com.apple.dock launchanim -bool true
# Hot corners: 1 = disabled, 10 = put display to sleep
w com.apple.dock wvous-tl-corner -int 1
w com.apple.dock wvous-tr-corner -int 10
w com.apple.dock wvous-br-corner -int 1

### Finder -----------------------------------------------------------------------
w com.apple.finder AppleShowAllFiles -bool true               # show hidden files
w com.apple.finder ShowPathbar -bool true
w com.apple.finder ShowStatusBar -bool false
w com.apple.finder FXPreferredViewStyle -string Nlsv          # list view
w com.apple.finder NewWindowTarget -string PfHm               # new windows open the home folder
w com.apple.finder NewWindowTargetPath -string "file://$HOME/"
w com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
w com.apple.finder ShowHardDrivesOnDesktop -bool false
w com.apple.finder ShowRemovableMediaOnDesktop -bool false
# No .DS_Store on network or USB volumes
w com.apple.desktopservices DSDontWriteNetworkStores -bool true
w com.apple.desktopservices DSDontWriteUSBStores -bool true

### Window management ------------------------------------------------------------
w com.apple.WindowManager GloballyEnabled -bool false         # Stage Manager off
w com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
w com.apple.WindowManager EnableTiledWindowMargins -bool false

### Menu bar clock ---------------------------------------------------------------
w com.apple.menuextra.clock ShowAMPM -bool true
w com.apple.menuextra.clock ShowDate -int 0
w com.apple.menuextra.clock ShowDayOfWeek -bool true

### Screenshots and screen recordings --------------------------------------------
mkdir -p "$SCREENSHOT_DIR"
w com.apple.screencapture location -string "$SCREENSHOT_DIR"
w com.apple.screencapture target -string file
w com.apple.screencapture style -string selection
w com.apple.screencapture video -bool true
w com.apple.screencapture showsClicks -bool true

### Apply ------------------------------------------------------------------------
if [ "$RESTART" -eq 1 ]; then
  for app in Dock Finder SystemUIServer; do
    killall "$app" >/dev/null 2>&1 || true
  done
  echo "Done. Some settings (appearance, keyboard, trackpad) need a log out to fully apply."
fi
