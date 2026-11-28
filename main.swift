// mmf-game-scroll
// Turns off Mac Mouse Fix smooth scrolling while Minecraft (Java) is the frontmost app,
// and puts the previous setting back when you switch away.
//
// It works by editing Mac Mouse Fix's config.plist and then sending the Mac Mouse Fix helper
// the same "configFileChanged" message its own settings window sends, so it reloads right away.
// (The helper does not watch the file by itself in Mac Mouse Fix 3.)
// That message is an internal detail of Mac Mouse Fix 3.1.0 and may change in a later version.
//
// Install: ./install.sh   (builds this file and runs it as a login agent)
// Build:   swiftc -O main.swift -o mmf-game-scroll
// Flags:  --apply / --restore / --notify  do one step and exit (for testing)

import AppKit

// MARK: Settings

/// Config values to use while the game is in front: (section, key, value).
/// To bypass Mac Mouse Fix scrolling completely instead, use ("General", "scrollKillSwitch", true).
/// Note that the kill switch also drops Mac Mouse Fix's direction reversal.
let overrides: [(section: String, key: String, value: NSObject)] = [
    ("Scroll", "smooth", "off" as NSString),
]

/// The frontmost app counts as the game if its executable is `java` and its path mentions Minecraft.
/// (The Minecraft Java process has no bundle ID, so it has to be matched by path.)
func isGame(_ app: NSRunningApplication?) -> Bool {
    guard let path = app?.executableURL?.path.lowercased() else { return false }
    let name = (path as NSString).lastPathComponent
    return (name == "java" || name == "javaw") && path.contains("minecraft")
}

// MARK: Paths

let home = FileManager.default.homeDirectoryForCurrentUser
let configURL = home.appendingPathComponent("Library/Application Support/com.nuebling.mac-mouse-fix/config.plist")
let stateURL = home.appendingPathComponent("Library/Application Support/mmf-game-scroll/saved-values.plist")

func log(_ message: String) {
    let stamp = ISO8601DateFormatter().string(from: Date())
    print("\(stamp) \(message)")
    fflush(stdout)
}

// MARK: Config read/write

func readPlist(_ url: URL) -> NSMutableDictionary? {
    guard let data = try? Data(contentsOf: url),
          let obj = try? PropertyListSerialization.propertyList(
              from: data, options: [.mutableContainers], format: nil)
    else { return nil }
    return obj as? NSMutableDictionary
}

func writePlist(_ dict: NSDictionary, to url: URL) -> Bool {
    guard let data = try? PropertyListSerialization.data(
        fromPropertyList: dict, format: .xml, options: 0)
    else { return false }
    do {
        try data.write(to: url, options: .atomic)
        return true
    } catch {
        log("write failed for \(url.lastPathComponent): \(error.localizedDescription)")
        return false
    }
}

// MARK: Tell the helper to reload

func notifyHelper() {
    guard let port = CFMessagePortCreateRemote(nil, "com.nuebling.mac-mouse-fix.helper" as CFString) else {
        log("Mac Mouse Fix helper is not running; nothing to notify")
        return
    }
    let message: NSDictionary = ["message": "configFileChanged"]
    guard let data = try? NSKeyedArchiver.archivedData(withRootObject: message, requiringSecureCoding: false) else { return }
    let status = CFMessagePortSendRequest(port, 0x420666, data as CFData, 1.0, 0, nil, nil)
    if status != kCFMessagePortSuccess { log("could not notify helper (status \(status))") }
}

// MARK: Apply / restore

/// Switch the config to the game values, remembering what was there before.
func applyOverrides() {
    if FileManager.default.fileExists(atPath: stateURL.path) { return } // already applied
    guard let config = readPlist(configURL) else { log("could not read Mac Mouse Fix config"); return }

    let saved = NSMutableDictionary()
    for o in overrides {
        guard let section = config[o.section] as? NSMutableDictionary,
              let current = section[o.key] as? NSObject else { continue }
        if current.isEqual(o.value) { continue }
        saved["\(o.section).\(o.key)"] = current
        section[o.key] = o.value
    }
    if saved.count == 0 { return } // nothing to change

    // Save the old values first, so they can always be restored.
    guard writePlist(saved, to: stateURL) else { return }
    if writePlist(config, to: configURL) {
        notifyHelper()
        log("game in front: applied \(saved.allKeys)")
    } else {
        try? FileManager.default.removeItem(at: stateURL)
    }
}

/// Put back the values that applyOverrides() replaced.
func restoreOverrides() {
    guard let saved = readPlist(stateURL) else { return } // nothing applied
    guard let config = readPlist(configURL) else { log("could not read Mac Mouse Fix config"); return }

    for o in overrides {
        guard let old = saved["\(o.section).\(o.key)"] as? NSObject,
              let section = config[o.section] as? NSMutableDictionary,
              let current = section[o.key] as? NSObject else { continue }
        // Only restore if the value is still ours; if you changed it in the meantime, keep yours.
        if current.isEqual(o.value) { section[o.key] = old }
    }
    if writePlist(config, to: configURL) {
        try? FileManager.default.removeItem(at: stateURL)
        notifyHelper()
        log("game not in front: restored \(saved.allKeys)")
    }
}

func update(frontmost app: NSRunningApplication?) {
    if isGame(app) { applyOverrides() } else { restoreOverrides() }
}

// MARK: Main

let args = CommandLine.arguments
if args.contains("--apply") { applyOverrides(); exit(0) }
if args.contains("--restore") { restoreOverrides(); exit(0) }
if args.contains("--notify") { notifyHelper(); exit(0) }

let app = NSApplication.shared
app.setActivationPolicy(.prohibited) // no Dock icon, no menu bar

let center = NSWorkspace.shared.notificationCenter
center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
    update(frontmost: note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
}
center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
    if isGame(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication) { restoreOverrides() }
}

// Restore on quit so the setting is never left switched off.
var signalSources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT, SIGHUP] {
    signal(sig, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    source.setEventHandler { restoreOverrides(); exit(0) }
    source.resume()
    signalSources.append(source)
}

log("started")
update(frontmost: NSWorkspace.shared.frontmostApplication) // also cleans up after a crash
app.run()
