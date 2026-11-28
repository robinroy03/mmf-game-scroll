#!/bin/sh
# Stops mmf-game-scroll and removes what install.sh put on this Mac.
set -eu

LABEL="local.mmf-game-scroll"
DIR="$HOME/Library/Application Support/mmf-game-scroll"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

# Stopping it restores your Mac Mouse Fix settings.
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
    while launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; do sleep 0.2; done
fi

# If it was not running, restore any setting it left switched off.
if [ -x "$DIR/mmf-game-scroll" ]; then
    "$DIR/mmf-game-scroll" --restore || true
fi

rm -f "$PLIST" "$DIR/mmf-game-scroll" "$DIR/log.txt" "$DIR/saved-values.plist"
rmdir "$DIR" 2>/dev/null || true

echo "Uninstalled."
