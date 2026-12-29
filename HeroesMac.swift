import AppKit

func makeGameAppPicker() -> NSOpenPanel {
    let p = NSOpenPanel()
    p.message = "Choose the Porting Kit game app itself, not its Contents folder"
    p.canChooseFiles = false; p.canChooseDirectories = true
    p.treatsFilePackagesAsDirectories = true; p.allowedFileTypes = nil
    p.allowsMultipleSelection = false; p.prompt = "Choose Game App"
    return p
}

func wrapperIsRunning(_ wrapper: URL) throws -> Bool {
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/ps"); p.arguments = ["-axo", "command="]
    let pipe = Pipe(); p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
    try p.run(); let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    guard p.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else { throw modError("Could not check whether this game app is running. Close its game/editor and try again.") }
    let path = wrapper.path + "/Contents/"
    return text.split(separator: "\n").contains { $0.contains(path) }
}

final class Launcher: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let defaults: UserDefaults
    var window: NSWindow!
    let edition = NSSegmentedControl(labels: ["Complete", "Wake of Gods"], trackingMode: .selectOne, target: nil, action: nil)
    let appLabel = HeroesTheme.body("Choose the game app you installed with Porting Kit.")
    let folderLabel = HeroesTheme.body("No game folder selected", size: 11)
    let status = HeroesTheme.body("", size: 12)
    let artwork = HeroesArtworkView()
    var playButton: NSButton!, editorButton: NSButton!, shortcutsButton: NSButton!, folderButton: NSButton!, prepareButton: NSButton!
    var busy = false
    var selection: PKSelection? {
        guard let data = defaults.data(forKey: edition.selectedSegment == 1 ? "selection.wog" : "selection.complete") else { return nil }
        return try? JSONDecoder().decode(PKSelection.self, from: data)
    }
    init(defaults: UserDefaults = .standard) { self.defaults = defaults; super.init() }
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        let menu = NSMenu(); let item = NSMenuItem(); menu.addItem(item); let app = NSMenu(); item.submenu = app
        app.addItem(withTitle: "About Heroes III for Mac", action: #selector(about), keyEquivalent: "") .target = self
        app.addItem(.separator()); app.addItem(withTitle: "Quit Heroes III for Mac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSApp.mainMenu = menu
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 680), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.delegate = self; window.title = "Heroes III for Mac"; window.minSize = NSSize(width: 650, height: 600)
        window.contentView = buildInterface(); window.center(); window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
        refresh()
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { !busy }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { busy ? .terminateCancel : .terminateNow }
    func row(_ views: [NSView]) -> NSStackView { let s = NSStackView(views: views); s.orientation = .horizontal; s.spacing = 10; return s }
    func button(_ title: String, _ action: Selector, primary: Bool = false) -> NSButton { HeroesTheme.button(title, target: self, action: action, primary: primary) }
    func buildInterface() -> NSView {
        edition.selectedSegment = defaults.integer(forKey: "edition") == 1 ? 1 : 0
        edition.target = self; edition.action = #selector(changeEdition); edition.setAccessibilityLabel("Game edition")
        appLabel.maximumNumberOfLines = 2; folderLabel.maximumNumberOfLines = 2; folderLabel.isSelectable = true; folderLabel.lineBreakMode = .byTruncatingMiddle
        artwork.heightAnchor.constraint(equalToConstant: 135).isActive = true
        playButton = button("Play", #selector(play), primary: true); playButton.keyEquivalent = "\r"
        editorButton = button("Map Editor", #selector(editor))
        shortcutsButton = button("Create missing shortcuts…", #selector(shortcuts))
        prepareButton = button("Prepare WoG installer…", #selector(prepareInstaller))
        folderButton = button("Choose game folder…", #selector(chooseFolder))
        let actions = row([playButton, editorButton])
        let choose = row([button("Choose game app…", #selector(chooseApp)), folderButton])
        let mods = NSPopUpButton(); mods.pullsDown = true; mods.addItem(withTitle: "Maps & Mods")
        for (title, action) in [("Import map / preset / package…", #selector(importFile)), ("Install Codex script…", #selector(installScript)), ("WoG Setup / Updates…", #selector(updater)), ("WoG feature on/off help", #selector(options)), ("Open Maps", #selector(maps)), ("Open Saves", #selector(saves)), ("Open Presets", #selector(presets)), ("Open Editable Sources", #selector(sources)), ("Back up game and saves…", #selector(backup)), ("Restore WoG backup…", #selector(restore))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: ""); item.target = self; mods.menu?.addItem(item)
        }
        let tools = row([mods, button("Open game folder", #selector(openFolder)), button("Installation", #selector(guide))])
        let info = HeroesTheme.body("Play opens HD Launcher. Select h3wog.exe for WoG, keep HD+ off, then press Play.", size: 12)
        let game = HeroesTheme.card("Your game", "", views: [edition, appLabel, folderLabel, choose, actions, info])
        let setup = HeroesTheme.card("Maps, mods and setup", "Use WoG Options for feature checkboxes and presets before a new scenario.", views: [tools, row([shortcutsButton, prepareButton]), status])
        let stack = NSStackView(views: [artwork, game, setup]); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 14
        let document = SuiteDocument(); stack.translatesAutoresizingMaskIntoConstraints = false; document.addSubview(stack)
        let scroll = NSScrollView(); scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.documentView = document
        let root = SuiteBackground(frame: .zero); root.addSubview(scroll); scroll.translatesAutoresizingMaskIntoConstraints = false; document.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor), scroll.topAnchor.constraint(equalTo: root.topAnchor), scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 18), stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -18), stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 18), stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -18)
        ])
        for v in [artwork, game, setup] { v.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        return root
    }
    func show(_ text: String) { let a = NSAlert(); a.messageText = "Heroes III for Mac"; a.informativeText = text; a.runModal() }
    func attempt(_ action: () throws -> Void) { do { try action() } catch { show(error.localizedDescription) }; refresh() }
    func selected() throws -> PKSelection { guard let s = selection else { throw modError("Choose your Porting Kit game app and game folder first.") }; _ = try s.checked(); return s }
    func remember(_ selection: PKSelection) throws {
        defaults.set(try JSONEncoder().encode(selection), forKey: selection.wog ? "selection.wog" : "selection.complete")
    }
    func refresh() {
        edition.isEnabled = !busy
        artwork.showsWoG = edition.selectedSegment == 1
        let s = selection
        var valid = false
        do { if let s { _ = try s.checked(); valid = true } } catch { status.stringValue = error.localizedDescription }
        appLabel.stringValue = s.map { URL(fileURLWithPath: $0.wrapper).lastPathComponent } ?? "Choose the game app you installed with Porting Kit."
        folderLabel.stringValue = s?.game ?? "No game folder selected"
        playButton?.isEnabled = valid && !busy; editorButton?.isEnabled = valid && !busy; shortcutsButton?.isEnabled = valid && !busy
        folderButton?.isEnabled = !busy
        prepareButton?.isEnabled = valid && !busy
        if valid, let s {
            let play = try? findShortcut(selection: s, action: .play), editor = try? findShortcut(selection: s, action: .editor)
            playButton?.isEnabled = play != nil && !busy; editorButton?.isEnabled = editor != nil && !busy
            status.stringValue = busy ? "Working… Please wait for this operation to finish." : play == nil || editor == nil ? "Game folder checked. Create missing native shortcuts before using Play or Map Editor." : "Ready. Existing game files and saves stay in this game app."
        } else if s == nil { status.stringValue = "New setup? Open Installation to install your owned game with Porting Kit." }
    }
    @objc func changeEdition() { guard !busy else { return }; defaults.set(edition.selectedSegment, forKey: "edition"); refresh() }
    @objc func chooseApp() { attempt {
        guard !busy else { return }
        let p = makeGameAppPicker()
        p.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        guard p.runModal() == .OK, let url = p.url else { return }
        let wrapper = try PKWrapper(url)
        try rememberWrapper(wrapper, defaults: defaults)
        if selection == nil { try selectFolder(wrapper) }

    } }
    func selectFolder(_ wrapper: PKWrapper) throws {
        let p = NSOpenPanel(); p.canChooseFiles = false; p.canChooseDirectories = true; p.treatsFilePackagesAsDirectories = true
        p.directoryURL = wrapper.drive.appendingPathComponent("Games"); p.message = "Choose the \(edition.selectedSegment == 1 ? "WoG" : "Complete") working folder in this game app"
        if p.runModal() == .OK, let url = p.url { try remember(PKSelection(wrapper: wrapper, game: url, wog: edition.selectedSegment == 1)) }
    }
    @objc func chooseFolder() { attempt {
        guard !busy else { return }
        if let path = defaults.string(forKey: "wrapper.selected") { try selectFolder(PKWrapper(URL(fileURLWithPath: path))) } else if let s = selection { try selectFolder(PKWrapper(URL(fileURLWithPath: s.wrapper))) } else { chooseApp() }
    } }
    func launch(_ action: PKAction) { attempt {
        guard !busy else { return }; let s = try selected()
        guard action != .updater || s.wog else { throw modError("Select Wake of Gods to use its updater.") }
        guard let shortcut = try findShortcut(selection: s, action: action) else { throw modError("Create the missing native shortcuts first. This opens only the shortcut for the selected game folder.") }
        if action == .updater { try checkUpdaterTarget(s); guard try confirmClosed(s) else { return }; let snapshot = try backupGameFolder(URL(fileURLWithPath: s.game)); show("Backup created, including saves:\n\(snapshot.path)\n\nThe original updater will open. Check its displayed destination matches the selected WoG folder before installing.") }
        if action == .play { try prepareWoGDefaults(s) }
        _ = try s.checked()
        let config = NSWorkspace.OpenConfiguration(); config.activates = true; busy = true
        NSWorkspace.shared.openApplication(at: shortcut, configuration: config) { [weak self] _, error in DispatchQueue.main.async {
            self?.busy = false; if let error { self?.show(error.localizedDescription) }; self?.refresh()
        } }
    } }
    @objc func play() { launch(.play) }; @objc func editor() { launch(.editor) }; @objc func updater() { launch(.updater) }
    func confirmClosed(_ s: PKSelection) throws -> Bool {
        _ = try s.checked()
        guard try !wrapperIsRunning(URL(fileURLWithPath: s.wrapper)) else { throw modError("This game app still has running programs. Close its game, HD Launcher, editor and Wine session normally in Porting Kit before changing files. Other game apps can stay open.") }
        let a = NSAlert(); a.messageText = "Are this game app's windows closed?"; a.informativeText = "Close the game, HD Launcher, editor and updater for the selected game app before changing files. Saves are included in backups."
        a.addButton(withTitle: "They are closed"); a.addButton(withTitle: "Cancel")
        return a.runModal() == .alertFirstButtonReturn
    }
    func changeFiles(_ action: @escaping (PKSelection) throws -> String) { attempt {
        guard !busy else { return }; let s = try selected(); guard try confirmClosed(s) else { return }
        busy = true; refresh()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { () -> String in _ = try s.checked(); guard try !wrapperIsRunning(URL(fileURLWithPath: s.wrapper)) else { throw modError("The game app started running. Close it before trying again.") }; return try action(s) }
            DispatchQueue.main.async { self.busy = false; switch result { case .success(let text): self.show(text); case .failure(let error): self.show(error.localizedDescription) }; self.refresh() }
        }
    } }
    @objc func prepareInstaller() { attempt {
        guard !busy else { return }
        let s = try selected(); let wrapper = try s.checked()
        let input = NSOpenPanel(); input.message = "Choose the classic WoG 3.58f allinon1.zip"; input.allowedFileTypes = ["zip"]
        guard input.runModal() == .OK, let archive = input.url else { return }
        let update = NSOpenPanel(); update.message = "Choose the matching 2006 script_update.wog"; update.allowedFileTypes = ["wog"]
        guard update.runModal() == .OK, let scriptUpdate = update.url else { return }
        try verifyScriptUpdate(scriptUpdate)
        let output = NSSavePanel(); output.title = "Save prepared WoG installer folder"; output.nameFieldStringValue = "WoG Installer " + String(UUID().uuidString.prefix(8)); output.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        guard output.runModal() == .OK, let destination = output.url else { return }
        busy = true; refresh()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try prepareWoG(archive: archive, wrapper: wrapper, destination: destination, scriptUpdate: scriptUpdate) }
            DispatchQueue.main.async { self.busy = false
                switch result { case .success: NSWorkspace.shared.open(destination); self.show("Installer files are ready. Follow Installation → Add classic WoG to copy these files into a separate WoG game's Update folder and run Install.exe with Wineskin. Nothing was installed or changed in your game."); case .failure(let error): self.show(error.localizedDescription) }; self.refresh()
            }
        }
    } }
    @objc func shortcuts() { changeFiles { s in
        var created: [String] = []
        for action in PKAction.allCases where action != .updater || s.wog { created.append(try createShortcut(selection: s, action: action).lastPathComponent) }
        try prepareWoGDefaults(s)
        return "Native shortcuts are ready in the game app's Contents folder. Existing shortcuts and the main launch target were preserved.\n\n" + created.joined(separator: "\n")
    } }
    @objc func importFile() {
        guard !busy else { return }
        let p = NSOpenPanel(); p.message = "Choose a .h3m map, .dat preset or classic .wog package"; p.allowedFileTypes = ["h3m", "dat", "wog"]
        if p.runModal() == .OK, let url = p.url { changeFiles { s in try importGameFile(url, into: URL(fileURLWithPath: s.game), isWoG: s.wog).instructions } }
    }
    @objc func installScript() {
        guard !busy else { return }
        let p = NSOpenPanel(); p.message = "Choose the numbered ERM source; keep matching ERS/ERT files beside it"; p.allowedFileTypes = ["erm"]
        if p.runModal() == .OK, let url = p.url { changeFiles { s in guard s.wog else { throw modError("Select Wake of Gods first.") }; return try importScript(url, into: URL(fileURLWithPath: s.game)).instructions } }
    }
    @objc func backup() { changeFiles { s in "Backup created, including saves:\n" + (try backupGameFolder(URL(fileURLWithPath: s.game))).path } }
    @objc func restore() {
        guard !busy else { return }
        let p = NSOpenPanel(); p.canChooseFiles = false; p.canChooseDirectories = true; p.treatsFilePackagesAsDirectories = true; p.message = "Choose the inner WoG game folder in .homm35-backups/before-mod-…"
        if let s = selection { p.directoryURL = SuiteFolders(game: URL(fileURLWithPath: s.game)).backups }
        if p.runModal() == .OK, let url = p.url { changeFiles { s in
            guard s.wog else { throw modError("Select Wake of Gods first.") }; let wrapper = try s.checked(); let result = try restoreWoGBackup(url, bottleDirectory: wrapper.prefix)
            return "Independent WoG copy restored, including its saved games:\n\(result.game.path)\n\nChoose this new game folder, then create its native shortcuts. Previous games and backups are retained. Pending packages held aside: \(result.packageCount)."
        } }
    }
    func openGameFolder(_ name: String) { attempt { let s = try selected(); let game = URL(fileURLWithPath: s.game); let target = name.isEmpty ? game : game.appendingPathComponent(name)
        guard target.resolvingSymlinksInPath() == game || within(target.resolvingSymlinksInPath(), game) else { throw modError("This folder points outside the selected game.") }
        guard FileManager.default.fileExists(atPath: target.path) else { show("This folder has not been created yet.\n\(target.path)"); return }; NSWorkspace.shared.open(target)
    } }
    @objc func openFolder() { openGameFolder("") }; @objc func maps() { openGameFolder("Maps") }; @objc func saves() { openGameFolder("Games") }; @objc func presets() { openGameFolder("Presets") }; @objc func sources() { openGameFolder("Workshop/Mod Sources") }
    @objc func options() { show("In WoG: New Game → Single Scenario → WoG Options. Tick features on or off; right-click for help. Use Save/Load for option presets and start a new scenario. A checkbox selects installed rules; it cannot uninstall a package's resources. Codex scripts must be tested off → on → off in a disposable copy.") }
    @objc func guide() { if let url = URL(string: "https://github.com/dawi118/heroes-iii-mac/blob/v1.0.0/docs/INSTALL.md") { NSWorkspace.shared.open(url) } }
    @objc func about() { show("Heroes III for Mac 1.0.0\nPorting Kit launcher · GPL software\n\nUse your own GOG game. Game/runtime payloads are not included. Compatibility and source accompany this app.") }
}

runScriptValidationCLIIfRequested()
if CommandLine.arguments.contains("--self-test") {
    do { try runSelfTests(); exit(0) } catch { fputs(error.localizedDescription + "\n", stderr); exit(1) }
}
if let index = CommandLine.arguments.firstIndex(of: "--prepare-wog"), CommandLine.arguments.count > index + 3 {
    do { try prepareWoG(archive: URL(fileURLWithPath: CommandLine.arguments[index + 2]), wrapper: PKWrapper(URL(fileURLWithPath: CommandLine.arguments[index + 1])), destination: URL(fileURLWithPath: CommandLine.arguments[index + 3]), scriptUpdate: CommandLine.arguments.count > index + 4 ? URL(fileURLWithPath: CommandLine.arguments[index + 4]) : nil); print("PASS: exact checked WoG installer files prepared; no game changed"); exit(0) } catch { fputs(error.localizedDescription + "\n", stderr); exit(1) }
}
if let index = CommandLine.arguments.firstIndex(of: "--check-wrapper"), CommandLine.arguments.count > index + 1 {
    do {
        let wrapper = try PKWrapper(URL(fileURLWithPath: CommandLine.arguments[index + 1]))
        for wog in [false, true] { for game in try wrapper.candidates(wog: wog) {
            let s = try PKSelection(wrapper: wrapper, game: game, wog: wog)
            print("\(wog ? "WoG" : "Complete"): \(game.lastPathComponent)")
            for action in PKAction.allCases where action != .updater || wog { if action == .updater { try checkUpdaterTarget(s) }; print("  \(action.title): \((try findShortcut(selection: s, action: action)) == nil ? "needs native shortcut" : "native shortcut validated")") }
        } }; exit(0)
    } catch { fputs(error.localizedDescription + "\n", stderr); exit(1) }
}
let application = NSApplication.shared
let isolatedSuite = ProcessInfo.processInfo.environment["HEROES_MAC_PREFERENCES_SUITE"]
let launcher = Launcher(defaults: isolatedSuite.flatMap(UserDefaults.init(suiteName:)) ?? .standard)
application.delegate = launcher
if CommandLine.arguments.contains("--layout-test") { do { try testLayout(launcher); exit(0) } catch { fputs(error.localizedDescription + "\n", stderr); exit(1) } }
application.run()
