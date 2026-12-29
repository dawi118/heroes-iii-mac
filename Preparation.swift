import Foundation

let woGPayload: [String: String] = [
    "Install.exe": "f740d57328500e2f0eaaa4cbb9955882d3d1c00a75a3806e7ccf91dd29327faa",
    "UNRAR.DLL": "d951f13927ddfcee6477838ef34ffc1bea4dc05e1f9ee70152a4ccf7d40f1750",
    "lang.txt": "1db07ced0ee3754c392de9d391fb847e3823aa5608cd449c8f46c178050f209b",
    "main1.wog": "6f98733f58594ac85993c556ba7d4b7b4bdf02a450db07e84e841e12b97e73f6",
    "main2.wog": "78ec1d87f54efd71418953e7a8c04aff8996669e738e3daee4139a5d29455419",
    "main3.wog": "97f13533c29bce0dc5a2de040f59b755f833493a21bc6c945905551f8cb7e43b",
    "main4.wog": "08e46fbb428a340d8906609d081db43cdb2b6414172717b8f4af2b19b95c6b72",
    "main6_optional.wog": "bf911958a2d6570dcd4b5396d6c8b8e53b53d2d4f66e9c8c5178e6cdbeb1d815",
    "main7_optional.wog": "bb75c02452a592145bd1d1153e2c9d02d168d2898f299e4ad4e1cc6ebb3b5548",
    "main8_optional.wog": "ec5f273a2be9ee3f2f27890b7af4303cded037eab1e442cc29486dcd9d617388"
]
func runTool(_ executable: URL, _ arguments: [String]) throws {
    let p = Process(); p.executableURL = executable; p.arguments = arguments
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    try p.run(); p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw modError("The extraction tool did not finish (\(p.terminationStatus)). No game files were changed.") }
}
func prepareWoG(archive: URL, wrapper: PKWrapper, destination: URL, scriptUpdate: URL? = nil) throws {
    try regularFile(archive)
    guard try digest(archive) == "8f210d789c8c3f799549bc67a5d48ee346036ded726c298ddfb95301e3cfc41a" else { throw modError("Choose the checked classic 3.58f allinon1.zip. This file differs from the tested archive.") }
    if let scriptUpdate { try verifyScriptUpdate(scriptUpdate) }
    let tool = wrapper.app.appendingPathComponent("Contents/Wineskin.app/Contents/Resources/unrar")
    try ordinaryPath(tool.deletingLastPathComponent(), below: wrapper.app); try regularFile(tool)
    guard try digest(tool) == "aa915beff7c66ec40d83e2dd2191d558d4add1b73ed8d865fb4c18d96557c7ae", FileManager.default.isExecutableFile(atPath: tool.path) else { throw modError("The game's bundled extraction tool is not the checked version.") }
    let fm = FileManager.default
    guard !fm.fileExists(atPath: destination.path), !within(destination.resolvingSymlinksInPath(), wrapper.app) else { throw modError("Choose a new installer folder outside the game app, for example in Downloads.") }
    let scratch = fm.temporaryDirectory.appendingPathComponent("heroes-wog-preparation-" + UUID().uuidString)
    try fm.createDirectory(at: scratch, withIntermediateDirectories: false); defer { try? fm.removeItem(at: scratch) }
    try runTool(URL(fileURLWithPath: "/usr/bin/ditto"), ["-x", "-k", "--noextattr", "--norsrc", archive.path, scratch.path])
    let first = scratch.appendingPathComponent("wog358f.part01.exe")
    try regularFile(first)
    let output = scratch.appendingPathComponent("Installer"); try fm.createDirectory(at: output, withIntermediateDirectories: false)
    try runTool(tool, ["e", "-o-", "-idq", first.path] + woGPayload.keys.sorted() + [output.path + "/"])
    for (name, expected) in woGPayload { guard try digest(output.appendingPathComponent(name)) == expected else { throw modError("Extracted \(name) differs from the checked installer. No game files were changed.") } }
    if let scriptUpdate {
        let updates = output.appendingPathComponent("2006 Update"); try fm.createDirectory(at: updates, withIntermediateDirectories: false)
        try fm.copyItem(at: scriptUpdate, to: updates.appendingPathComponent("script_update.wog"))
    }
    try fm.copyItem(at: output, to: destination)
}
// The native updater reads this registry value, even when opened from a different
// game folder. Read-only validation prevents updating an old installation after
// a restore/selection change; no raw Wine or registry-edit command is run.
func checkUpdaterTarget(_ selection: PKSelection, profile: PKProfile = .checked) throws {
    let wrapper = try selection.checked(profile: profile)
    let text = try String(contentsOf: wrapper.prefix.appendingPathComponent("system.reg"), encoding: .utf8)
    let key = "[Software\\\\Wow6432Node\\\\New Life of Heroes\\\\Heroes of Might and Magic III\\\\3.5]"
    let sections = text.components(separatedBy: "\n[")
    let matching = sections.filter { ("[" + $0.trimmingCharacters(in: CharacterSet(charactersIn: "["))).hasPrefix(key) }
    let expected = try woGUpdaterPath(game: URL(fileURLWithPath: selection.game), bottleDirectory: wrapper.prefix).replacingOccurrences(of: "\\", with: "\\\\")
    guard matching.count == 1, matching[0].components(separatedBy: .newlines).filter({ $0.hasPrefix("\"AppPath\"=") }) == ["\"AppPath\"=\"" + expected + "\""] else { throw modError("WoG's updater is registered to a different folder. It was not opened. Use the original WoG installer through this game app's Wineskin utility to register the intended copy before installing packages. Play and Map Editor remain available.") }
}

func verifyScriptUpdate(_ file: URL) throws {
    try regularFile(file)
    guard try digest(file) == "e63a446c6413490521123a21848a07687e527a302d25a403b025a5b86d502332" else { throw modError("Choose the checked 2006 script_update.wog. This file differs from the tested update; nothing was installed.") }
}
