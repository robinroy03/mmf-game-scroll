#!/bin/sh
# Builds mmf-game-scroll and runs it as a login agent. Safe to run again to update.
set -eu

LABEL="local.mmf-game-scroll"
DIR="$HOME/Library/Application Support/mmf-game-scroll"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SRC="$(cd "$(dirname "$0")" && pwd)"
DOMAIN="gui/$(id -u)"

if ! command -v swiftc >/dev/null 2>&1; then
    echo "swiftc not found. Install the Xcode Command Line Tools first:  xcode-select --install" >&2
    exit 1
fi
if [ ! -f "$HOME/Library/Application Support/com.nuebling.mac-mouse-fix/config.plist" ]; then
    echo "Mac Mouse Fix config not found. Install Mac Mouse Fix 3 and open it once first." >&2
    exit 1
fi

mkdir -p "$DIR" "$HOME/Library/LaunchAgents"

# Stop a running copy first. It restores your Mac Mouse Fix settings when it quits.
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
    while launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; do sleep 0.2; done
fi

echo "Building..."
swiftc -O "$SRC/main.swift" -o "$DIR/mmf-game-scroll"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$DIR/mmf-game-scroll</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>LimitLoadToSessionType</key>
	<string>Aqua</string>
	<key>StandardOutPath</key>
	<string>$DIR/log.txt</string>
	<key>StandardErrorPath</key>
	<string>$DIR/log.txt</string>
</dict>
</plist>
EOF

launchctl bootstrap "$DOMAIN" "$PLIST"

echo "Installed and running."
echo "Log: $DIR/log.txt"
