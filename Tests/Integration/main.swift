import AppKit

// This helper has no windows, never becomes the active app and reads only a
// generated named pasteboard. The test driver targets only its own child PID.
final class Receiver: NSObject {
    let board: NSPasteboard
    var received = 0
    init(_ name: String) { board = NSPasteboard(name: .init(name)) }
    @objc func nativePaste() { verify(plain: true) }
    @objc func regularPaste() { verify(plain: false) }
    func verify(plain: Bool) {
        guard plain == (received == 0),
              (board.data(forType: .html) != nil) == plain,
              board.string(forType: .string) == "  Sample 👋\n" else { exit(2) }
        received += 1
        if received == 2 { exit(0) }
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
item.setString("  Sample 👋\n", forType: .string)
item.setString("<b>Sample</b>", forType: .html)
board.writeObjects([item])
let child = Process()
child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
child.arguments = [board.name.rawValue]
try child.run()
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
Thread.sleep(forTimeInterval: 0.1)
let clipboard = Clipboard(board)
try clipboard.paste(ifCurrent: { child.isRunning }) { PasteCommands.invoke(regular) }
child.waitUntilExit()
clipboard.restore()
guard child.terminationStatus == 0, board.string(forType: .html) == "<b>Sample</b>" else {
    print("Receiver failed: \(child.terminationStatus)")
    exit(6)
}
print("Passed native and fallback paste into an isolated AppKit process.")
