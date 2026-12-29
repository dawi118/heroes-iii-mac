import AppKit
import CryptoKit

func digest(_ file: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
}
func plist(_ file: URL) throws -> [String: Any] {
    try regularFile(file)
    guard let value = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any] else { throw modError("Unreadable application settings: \(file.lastPathComponent)") }
    return value
}
func regularFile(_ file: URL) throws {
    let v = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard v.isRegularFile == true, v.isSymbolicLink != true, (v.fileSize ?? 0) > 0 else { throw modError("Missing, empty or linked file: \(file.lastPathComponent)") }
}
func ordinaryDirectory(_ directory: URL) throws {
    let v = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    guard v.isDirectory == true, v.isSymbolicLink != true else { throw modError("Select an ordinary folder rather than a symbolic link: \(directory.lastPathComponent)") }
}
func within(_ child: URL, _ root: URL) -> Bool {
    let c = child.standardizedFileURL.pathComponents, r = root.standardizedFileURL.pathComponents
    return c.count > r.count && Array(c.prefix(r.count)) == r
}
func ordinaryPath(_ child: URL, below root: URL) throws {
    guard within(child, root) else { throw modError("The selected folder belongs to a different game app.") }
    var current = child.standardizedFileURL
    while current.path != root.standardizedFileURL.path { try ordinaryDirectory(current); current.deleteLastPathComponent() }
    try ordinaryDirectory(root)
}
func fileIdentity(_ file: URL) throws -> String {
    let a = try FileManager.default.attributesOfItem(atPath: file.path)
    return "\(a[.systemNumber] ?? ""):\(a[.systemFileNumber] ?? "")"
}

struct SuiteFolders {
    let game: URL
    var maps: URL { game.appendingPathComponent("Maps") }
    var saves: URL { game.appendingPathComponent("Games") }
    var scripts: URL { game.appendingPathComponent("Data/s") }
    var presets: URL { game.appendingPathComponent("Presets") }
    var sources: URL { game.appendingPathComponent("Workshop/Mod Sources") }
    var backups: URL { game.deletingLastPathComponent().appendingPathComponent(".homm35-backups") }
}
func requireWorkingCopy(_ game: URL) throws {
    let parts = (game.standardizedFileURL.pathComponents + game.resolvingSymlinksInPath().pathComponents).map { $0.lowercased() }
    guard !parts.contains(".homm35-backups"), !parts.contains("gog games") else { throw modError("Keep the original GOG installation and retained backups intact. Choose a separate working copy under drive_c/Games. See Installation.") }
}

// Native dispatch keeps the wrapper's main target intact. One-time WoG setup
// below backs up and initializes its sound/message preferences while idle.
// Unknown vendor generations need renewed qualification.
struct PKProfile {
    var launcherHash = "217d7f3cf154d7117103934c9ec9b952b7209412132f2ad61565fb24d6e56697"
    var shortcutHash = "480c85c709e9320e0143ecac7816a9d955f46a004844fc6e6006a9b2cdebffca"
    var engineVersion = "wine sikarugir 10.0 (revision 3)"
    static let checked = PKProfile()
}
struct PKWrapper {
    let app: URL
    let prefix: URL
    let drive: URL
    let bundleID: String
    let identity: String
    let profile: PKProfile
    init(_ selected: URL, profile: PKProfile = .checked) throws {
        try ordinaryDirectory(selected)
        app = selected.resolvingSymlinksInPath().standardizedFileURL
        guard app.pathExtension == "app" else { throw modError("Choose the game app created by Porting Kit, rather than Porting Kit itself.") }
        prefix = app.appendingPathComponent("Contents/SharedSupport/prefix"); drive = prefix.appendingPathComponent("drive_c")
        try ordinaryPath(drive, below: app)
        let info = try plist(app.appendingPathComponent("Contents/Info.plist"))
        guard info["CFBundleVersion"] as? String == "3.0.6_2", info["CFBundleExecutable"] as? String == "wineskinlauncher",
              let identifier = info["CFBundleIdentifier"] as? String, !identifier.isEmpty,
              info["CLI Custom Commands"] as? String == "" else { throw modError("This game app uses an unqualified wrapper layout or custom startup commands. Version 1 supports the tested Porting Kit 3.0.6_2 game wrapper. See Compatibility.") }
        bundleID = identifier
        let launcher = app.appendingPathComponent("Contents/MacOS/wineskinlauncher")
        try ordinaryPath(launcher.deletingLastPathComponent(), below: app); try regularFile(launcher)
        let scriptLookup = app.appendingPathComponent("Contents/MacOS/WineskinLauncher")
        guard FileManager.default.isExecutableFile(atPath: launcher.path), try digest(launcher) == profile.launcherHash,
              try fileIdentity(scriptLookup) == fileIdentity(launcher) else { throw modError("The native wrapper launcher differs from the checked profile. Recheck the selected game app; no launch was attempted.") }
        let version = app.appendingPathComponent("Contents/SharedSupport/wine/version")
        try ordinaryPath(version.deletingLastPathComponent(), below: app); try regularFile(version)
        guard try String(contentsOf: version, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines) == profile.engineVersion else { throw modError("This Wine engine is not the version qualified for this release. See Compatibility.") }
        for name in ["system.reg", "user.reg"] { try regularFile(prefix.appendingPathComponent(name)) }
        let c = prefix.appendingPathComponent("dosdevices/c:")
        guard c.resolvingSymlinksInPath().path == drive.path else { throw modError("This game app's C: drive points elsewhere.") }
        identity = try [app, prefix, drive, launcher].map(fileIdentity).joined(separator: "|")
        self.profile = profile
    }
    func game(_ selected: URL, wog: Bool) throws -> URL {
        try ordinaryPath(selected.standardizedFileURL, below: drive)
        let game = selected.resolvingSymlinksInPath().standardizedFileURL
        try requireWorkingCopy(game)
        if !wog, FileManager.default.fileExists(atPath: game.appendingPathComponent("h3wog.exe").path) { throw modError("This folder contains WoG. Choose Wake of Gods, or select a separate Complete working copy.") }
        _ = try woGUpdaterPath(game: game, bottleDirectory: prefix)
        for name in [wog ? "h3wog.exe" : "Heroes3.exe", wog ? "H3WMAPED.EXE" : "h3maped.exe", "HD_Launcher.exe", "Data/H3bitmap.lod", "Data/H3sprite.lod", "Data/Heroes3.snd"] { try regularFile(game.appendingPathComponent(name)) }
        try ordinaryPath(game.appendingPathComponent("Data"), below: drive)
        return game
    }
    func candidates(wog: Bool) throws -> [URL] {
        let games = drive.appendingPathComponent("Games")
        guard FileManager.default.fileExists(atPath: games.path) else { return [] }
        try ordinaryPath(games, below: drive)
        return try FileManager.default.contentsOfDirectory(at: games, includingPropertiesForKeys: nil).compactMap { try? game($0, wog: wog) }.sorted { $0.path < $1.path }
    }
}

enum PKAction: String, CaseIterable {
    case play, editor, updater
    func executable(wog: Bool) -> String {
        switch self { case .play: return "HD_Launcher.exe"; case .editor: return wog ? "H3WMAPED.EXE" : "h3maped.exe"; case .updater: return "H3wUpd.exe" }
    }
    var title: String { switch self { case .play: return "Play"; case .editor: return "Map Editor"; case .updater: return "WoG Updater" } }
}
struct PKSelection: Codable {
    let wrapper: String
    let game: String
    let wog: Bool
    let bundleID: String
    let identity: String
    init(wrapper: PKWrapper, game: URL, wog: Bool) throws {
        self.wrapper = wrapper.app.path; self.game = try wrapper.game(game, wog: wog).path
        self.wog = wog; bundleID = wrapper.bundleID; identity = wrapper.identity
    }
    func checked(profile: PKProfile = .checked) throws -> PKWrapper {
        let current = try PKWrapper(URL(fileURLWithPath: wrapper), profile: profile)
        guard current.bundleID == bundleID, current.identity == identity else { throw modError("The selected game app changed or was replaced. Choose it again to confirm the current installation, including after a rename or Porting Kit update.") }
        _ = try current.game(URL(fileURLWithPath: game), wog: wog)
        return current
    }
    func target(_ action: PKAction) -> URL { URL(fileURLWithPath: game).appendingPathComponent(action.executable(wog: wog)) }
}
func validateShortcut(_ selected: URL, selection: PKSelection, wrapper: PKWrapper, action: PKAction) throws {
    try ordinaryDirectory(selected)
    let shortcut = selected.resolvingSymlinksInPath().standardizedFileURL
    guard shortcut.deletingLastPathComponent().path == wrapper.app.appendingPathComponent("Contents").path, shortcut.pathExtension == "app" else { throw modError("Keep native shortcuts in the game app's Contents folder.") }
    try ordinaryPath(shortcut.appendingPathComponent("Contents/MacOS"), below: wrapper.app)
    let info = try plist(shortcut.appendingPathComponent("Contents/Info.plist"))
    let config = try plist(shortcut.appendingPathComponent("Contents/Info.plist.cexe"))
    let script = shortcut.appendingPathComponent("Contents/MacOS/CustomEXE")
    try regularFile(script); try regularFile(selection.target(action))
    let relative = String(selection.target(action).path.dropFirst(wrapper.drive.path.count))
    guard info["CFBundleExecutable"] as? String == "CustomEXE", try digest(script) == wrapper.profile.shortcutHash,
          FileManager.default.isExecutableFile(atPath: script.path), config["Program Name and Path"] as? String == relative,
          config["Program Flags"] as? String == "", (config["use start.exe"] as? NSNumber)?.intValue == 0 else { throw modError("The native shortcut does not match this game folder, executable or checked template.") }
}
func findShortcut(selection: PKSelection, action: PKAction, profile: PKProfile = .checked) throws -> URL? {
    let wrapper = try selection.checked(profile: profile)
    let contents = wrapper.app.appendingPathComponent("Contents")
    return try FileManager.default.contentsOfDirectory(at: contents, includingPropertiesForKeys: nil).sorted { $0.path < $1.path }.first {
        (try? validateShortcut($0, selection: selection, wrapper: wrapper, action: action)) != nil
    }
}
// Copy only the installed vendor's reviewed template, on explicit user action.
// A unique destination and rollback leave existing shortcuts/configuration intact.
func createShortcut(selection: PKSelection, action: PKAction, profile: PKProfile = .checked) throws -> URL {
    let wrapper = try selection.checked(profile: profile)
    if let existing = try findShortcut(selection: selection, action: action, profile: profile) { return existing }
    let fm = FileManager.default
    let template = wrapper.app.appendingPathComponent("Contents/Wineskin.app/Contents/Resources/CustomEXE.app")
    try ordinaryPath(template.appendingPathComponent("Contents/MacOS"), below: wrapper.app)
    guard try digest(template.appendingPathComponent("Contents/MacOS/CustomEXE")) == profile.shortcutHash,
          try plist(template.appendingPathComponent("Contents/Info.plist"))["CFBundleExecutable"] as? String == "CustomEXE" else { throw modError("The bundled native shortcut template is not the checked version.") }
    let id = UUID().uuidString
    let destination = wrapper.app.appendingPathComponent("Contents/Heroes Mac \(selection.wog ? "WoG" : "Complete") \(action.title) \(id.prefix(8)).app")
    try fm.copyItem(at: template, to: destination)
    do {
        var config = try plist(destination.appendingPathComponent("Contents/Info.plist.cexe"))
        config["Program Name and Path"] = String(selection.target(action).path.dropFirst(wrapper.drive.path.count))
        config["Program Flags"] = ""; config["use start.exe"] = 0
        let data = try PropertyListSerialization.data(fromPropertyList: config, format: .xml, options: 0)
        try data.write(to: destination.appendingPathComponent("Contents/Info.plist.cexe"), options: .atomic)
        var info = try plist(destination.appendingPathComponent("Contents/Info.plist"))
        info["CFBundleIdentifier"] = "local.heroesiii.shortcut." + id.lowercased()
        info["CFBundleName"] = action.title
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: destination.appendingPathComponent("Contents/Info.plist"), options: .atomic)
        _ = try selection.checked(profile: profile)
        try validateShortcut(destination, selection: selection, wrapper: wrapper, action: action)
        return destination
    } catch { try? fm.removeItem(at: destination); throw error }
}

// An explicit wrapper choice retires every stale edition association. It never
// leaves a missing/ambiguous edition pointing into the previously chosen app.
func rememberWrapper(_ wrapper: PKWrapper, defaults: UserDefaults) throws {
    defaults.set(wrapper.app.path, forKey: "wrapper.selected")
    for key in ["selection.complete", "selection.wog"] { defaults.removeObject(forKey: key) }
    for wog in [false, true] {
        let candidates = try wrapper.candidates(wog: wog)
        if candidates.count == 1 {
            let selection = try PKSelection(wrapper: wrapper, game: candidates[0], wog: wog)
            defaults.set(try JSONEncoder().encode(selection), forKey: wog ? "selection.wog" : "selection.complete")
        }
    }
}

// One-time defaults for the selected WoG working copy. No saves or scripts are
// touched; the original settings remain in a unique local backup directory.
func hdDefault(_ text: String, key: String, value: String) throws -> String {
    let pattern = "(?m)^<" + NSRegularExpression.escapedPattern(for: key) + ">[^\\r\\n\\x00]*"
    let regex = try NSRegularExpression(pattern: pattern)
    let range = NSRange(text.startIndex..., in: text)
    guard regex.numberOfMatches(in: text, range: range) <= 1 else { throw modError("Duplicate HD setting: \(key)") }
    let line = "<\(key)> = \(value)"
    if regex.firstMatch(in: text, range: range) != nil { return regex.stringByReplacingMatches(in: text, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: line)) }
    let ending = text.hasSuffix("\0") ? "\0" : ""
    let body = ending.isEmpty ? text : String(text.dropLast())
    return body + (body.hasSuffix("\n") ? "" : "\n") + line + "\n" + ending
}
func audibleHDDefault(_ text: String, key: String) throws -> String {
    let pattern = "(?m)^<" + NSRegularExpression.escapedPattern(for: key) + ">[ \\t]*=[ \\t]*([0-9]+)[ \\t]*\\r?$"
    let re = try NSRegularExpression(pattern: pattern)
    if let match = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
       let r = Range(match.range(at: 1), in: text), let value = Int(text[r]), value > 0 && value <= 9 { return text }
    return try hdDefault(text, key: key, value: "5")
}
func woGRegistryDefaults(_ text: String) throws -> String {
    let key = "[Software\\\\Wow6432Node\\\\New Life of Heroes\\\\Heroes of Might and Magic III\\\\3.5]"
    let lines = text.components(separatedBy: "\n")
    let starts = lines.indices.filter { lines[$0].hasPrefix(key) }
    guard starts.count == 1 else { throw modError("Install classic WoG first; its sound settings were not found uniquely.") }
    let start = starts[0], end = lines.indices.first { $0 > start && lines[$0].hasPrefix("[") } ?? lines.count
    var section = Array(lines[start..<end])
    for name in ["Music Volume", "Sound Volume", "Last Music Volume", "Last Sound Volume"] {
        let prefix = "\"\(name)\"="
        let matches = section.indices.filter { section[$0].hasPrefix(prefix) }
        guard matches.count <= 1 else { throw modError("Duplicate WoG sound setting: \(name)") }
        if let i = matches.first {
            let value = section[i].dropFirst(prefix.count).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.hasPrefix("dword:"), let number = UInt32(value.dropFirst(6), radix: 16), number <= 9 else { throw modError("Unrecognized WoG sound setting: \(name)") }
            if number == 0 { section[i] = prefix + "dword:00000005" + (section[i].hasSuffix("\r") ? "\r" : "") }
        } else { section.insert(prefix + "dword:00000005", at: 1) }
    }
    return (Array(lines[..<start]) + section + Array(lines[end...])).joined(separator: "\n")
}
@discardableResult func prepareWoGDefaults(_ selection: PKSelection, profile: PKProfile = .checked, running: (() throws -> Bool)? = nil) throws -> Bool {
    guard selection.wog else { return false }
    let wrapper = try selection.checked(profile: profile), game = URL(fileURLWithPath: selection.game), fm = FileManager.default
    let local = game.appendingPathComponent(".homm35")
    if fm.fileExists(atPath: local.path) { try ordinaryPath(local, below: game) }
    let marker = local.appendingPathComponent("wog-defaults-v1.txt")
    let stamp = selection.game + "\n" + selection.identity + "\n"
    if fm.fileExists(atPath: marker.path) {
        try regularFile(marker)
        guard (try marker.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) < 8192 else { throw modError("Invalid WoG defaults record.") }
        if try String(contentsOf: marker, encoding: .utf8) == stamp { return false }
    }
    func idle() throws {
        _ = try selection.checked(profile: profile)
        guard try !(running?() ?? wrapperIsRunning(wrapper.app)) else { throw modError("Close this game app's game, HD Launcher and editor before its first WoG setup. Sound and object-message defaults are applied once, with a backup.") }
    }
    try idle()
    let settings = game.appendingPathComponent("_HD3_Data/Settings"); try ordinaryPath(settings, below: game)
    let hd = settings.appendingPathComponent("wog.ini"), template = settings.appendingPathComponent("#default#wog.ini")
    let hadHD = fm.fileExists(atPath: hd.path), input = hadHD ? hd : template
    try regularFile(input)
    let registry = wrapper.prefix.appendingPathComponent("system.reg"); try regularFile(registry)
    guard (try input.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) < 262144,
          (try registry.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) < 16777216 else { throw modError("Settings exceed the supported size.") }
    let oldHD = try Data(contentsOf: input), oldRegistry = try Data(contentsOf: registry)
    guard var text = String(data: oldHD, encoding: .utf8), let regText = String(data: oldRegistry, encoding: .utf8) else { throw modError("Unrecognized settings encoding.") }
    text = try hdDefault(text, key: "UI.AdvMgr.SkipMapMsgs", value: "0")
    text = try hdDefault(text, key: "HD+", value: "0")
    for key in ["Music Volume", "Sound Volume", "Last Music Volume", "Last Sound Volume"] { text = try audibleHDDefault(text, key: key) }
    let newRegistry = try woGRegistryDefaults(regText)
    if !fm.fileExists(atPath: local.path) { try fm.createDirectory(at: local, withIntermediateDirectories: false) }
    try ordinaryPath(local, below: game)
    let backup = local.appendingPathComponent("settings-before-defaults-" + UUID().uuidString)
    try fm.createDirectory(at: backup, withIntermediateDirectories: false)
    try oldHD.write(to: backup.appendingPathComponent(hadHD ? "wog.ini" : "default-wog.ini"), options: .withoutOverwriting)
    try oldRegistry.write(to: backup.appendingPathComponent("system.reg"), options: .withoutOverwriting)
    try idle()
    guard try Data(contentsOf: input) == oldHD, try Data(contentsOf: registry) == oldRegistry,
          hadHD || !fm.fileExists(atPath: hd.path) else { throw modError("Settings changed during setup; retry after closing this game app.") }
    var wroteHD = false, wroteRegistry = false
    do {
        try Data(text.utf8).write(to: hd, options: .atomic); wroteHD = true
        try Data(newRegistry.utf8).write(to: registry, options: .atomic); wroteRegistry = true
        try Data(stamp.utf8).write(to: marker, options: .atomic)
    } catch {
        if wroteRegistry { try oldRegistry.write(to: registry, options: .atomic) }
        if wroteHD { if hadHD { try oldHD.write(to: hd, options: .atomic) } else { try fm.removeItem(at: hd) } }
        throw error
    }
    return true
}
