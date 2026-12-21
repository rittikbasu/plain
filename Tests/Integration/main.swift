import AppKit

let samples = [
    ("https://www.tiktok.com/@demo/video/123?_t=abc&_r=1&keep=42#ok",
     "https://www.tiktok.com/@demo/video/123?keep=42#ok"),
    ("https://cdn.example.org/file?utm_source=abc&X-Amz-Signature=example",
     "https://cdn.example.org/file?utm_source=abc&X-Amz-Signature=example"),
    ("https://www.google.com/url?q=https%3A%2F%2Fexample.org%2F%3Futm_medium%3Demail%26keep%3D1",
     "https://example.org/?keep=1")
]
let originalText = "  Sample 👋\n"

// This helper has no windows, never becomes the active app and reads only a
// generated named pasteboard. The test driver targets only its own child PID.
final class Receiver: NSObject {
    let board: NSPasteboard
    var received = 0
    init(_ name: String) { board = NSPasteboard(name: .init(name)) }
    @objc func nativePaste() { verify(plain: true) }
    @objc func regularPaste() {
        if received == 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { self.verify(plain: false) }
        } else {
            verify(plain: false)
        }
    }
    func verify(plain: Bool) {
        let expected = received < 2 ? originalText : samples[received - 2].1
        guard plain == (received == 0),
              (board.data(forType: .html) != nil) == plain,
              board.string(forType: .string) == expected else { exit(2) }
        received += 1
        print("received")
        fflush(stdout)
        if received == 2 + samples.count { exit(0) }
    }
}
if CommandLine.arguments.count > 1 {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let receiver = Receiver(CommandLine.arguments[1])
    let main = NSMenu()
    let appItem = main.addItem(withTitle: "Fixture", action: nil, keyEquivalent: "")
    appItem.submenu = NSMenu(title: "Fixture")
    let edit = NSMenu(title: "Edit")
    main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
    edit.addItem(withTitle: "Paste", action: #selector(Receiver.regularPaste), keyEquivalent: "v").target = receiver
    edit.addItem(withTitle: "Paste as Text", action: #selector(Receiver.nativePaste), keyEquivalent: "").target = receiver
    app.mainMenu = main
    DispatchQueue.main.asyncAfter(deadline: .now()+5) { exit(3) }
    withExtendedLifetime(receiver) { app.run() }
    exit(4)
}
let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
let item = NSPasteboardItem()
item.setString(originalText, forType: .string)
item.setString("<b>Sample</b>", forType: .html)
board.writeObjects([item])
let child = Process()
child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
child.arguments = [board.name.rawValue]
let acknowledgments = Pipe()
child.standardOutput = acknowledgments
try child.run()
func waitForPaste() {
    // Service promised data requests while the other process is reading.
    var descriptor = pollfd(fd: acknowledgments.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
    while poll(&descriptor, 1, 0) == 0 {
        RunLoop.current.run(until: Date().addingTimeInterval(0.01))
    }
    guard !acknowledgments.fileHandleForReading.availableData.isEmpty else {
        print("Receiver did not acknowledge paste")
        exit(7)
    }
}
defer { if child.isRunning { child.terminate() } }
var actions = PasteCommands(pid: child.processIdentifier)
for _ in 0..<25 where actions.plain == nil {
    Thread.sleep(forTimeInterval: 0.08)
    actions = PasteCommands(pid: child.processIdentifier)
}
guard let native = actions.plain, let regular = actions.regular else {
    print("Could not inspect the fixture's Edit menu. Is the test runner trusted?")
    exit(1)
}
guard PasteCommands.invoke(native) else { exit(5) }
waitForPaste()
let clipboard = Clipboard(board)
try clipboard.paste(ifCurrent: { child.isRunning }) { PasteCommands.invoke(regular) }
waitForPaste()
RunLoop.current.run(until: Date().addingTimeInterval(0.35))
guard board.string(forType: .html) == "<b>Sample</b>" else {
    print("Original formatting was not restored")
    exit(6)
}
for (input, _) in samples {
    board.clearContents()
    board.setString(input, forType: .string)
    try clipboard.paste(cleanLinks: true, ifCurrent: { child.isRunning }) { PasteCommands.invoke(regular) }
    waitForPaste()
    RunLoop.current.run(until: Date().addingTimeInterval(0.35))
    guard board.string(forType: .string) == input else { exit(8) }
}
child.waitUntilExit()
guard child.terminationStatus == 0 else { exit(9) }
print("Passed native paste, fallback paste, link cleanup and restoration in an isolated AppKit process.")
