import AppKit
import ServiceManagement

final class Plain: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private lazy var status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var shortcut = Shortcut { [weak self] in self?.paste() }
    private let clipboard = Clipboard()
    private let menu = NSMenu()
    private var cleanLinks: Bool {
        get { UserDefaults.standard.bool(forKey: "cleanLinks") }
        set { UserDefaults.standard.set(newValue, forKey: "cleanLinks") }
    }
    private var hidden: Bool {
        get { UserDefaults.standard.bool(forKey: "hideIcon") }
        set {
            UserDefaults.standard.set(newValue, forKey: "hideIcon")
            status.isVisible = !newValue || !shortcut.active
        }
    }
    private var quittingObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: ["cleanLinks": true])
        menu.delegate = self
        menu.autoenablesItems = false
        status.menu = menu
        shortcut.register()
        updateIcon()
        status.isVisible = !hidden || !shortcut.active
        if !shortcut.active {
            // Only observe app exits while waiting for a competing shortcut.
            quittingObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
            ) { [weak self] _ in self?.retry() }
        }
    }

    private func updateIcon() {
        let ready = shortcut.active
        let label = ready ? "Plain — Paste Plain Text (⌥V)" :
            "Plain — Option-V is in use"
        status.button?.image = ready ? plainMark(label) :
            NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: label)
        status.button?.toolTip = label
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        hidden = false
        updateIcon()
        return true
    }

    @objc private func hideIcon() {
        if !UserDefaults.standard.bool(forKey: "hideExplained") {
            let alert = NSAlert()
            alert.messageText = "Hide Plain from the menu bar?"
            alert.informativeText = "⌥V will keep working. Open Plain from Spotlight or Applications to show the icon again."
            alert.addButton(withTitle: "Hide Icon")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            UserDefaults.standard.set(true, forKey: "hideExplained")
        }
        hidden = true
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if !shortcut.active { retry() }
        menu.removeAllItems()
        func add(_ text: String, _ action: Selector? = nil) -> NSMenuItem {
            let item = NSMenuItem(title: text, action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = action != nil
            menu.addItem(item)
            return item
        }
        if !shortcut.active {
            _ = add("⌥V is in use by another app.")
            _ = add("Retry Shortcut", #selector(retry))
            menu.addItem(.separator())
        }
        let paste = add("Paste Plain Text", #selector(pasteFromMenu))
        if shortcut.active {
            paste.keyEquivalent = "v"
            paste.keyEquivalentModifierMask = .option
        }
        menu.addItem(.separator())
        let links = add("Remove Link Tracking", #selector(toggleLinks))
        links.state = cleanLinks ? .on : .off
        links.toolTip = "Remove common trackers only when pasting a single web link with Plain."
        if !Destination.allAppsAllowed() {
            _ = add("Allow Pasting in All Apps…", #selector(requestAllApps))
        }
        let login = SMAppService.mainApp
        let pending = login.status == .requiresApproval
        let item = add(pending ? "Approve in Login Items…" : "Launch at Login", #selector(toggleLogin))
        item.state = login.status == .enabled ? .on : .off
        menu.addItem(.separator())
        let needsConfirmation = !UserDefaults.standard.bool(forKey: "hideExplained")
        _ = add(needsConfirmation ? "Hide Menu Bar Icon…" : "Hide Menu Bar Icon", #selector(hideIcon))
        _ = add("Quit Plain", #selector(quit))
    }

    @objc private func retry() {
        guard shortcut.register() else { return }
        if let quittingObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(quittingObserver)
            self.quittingObserver = nil
        }
        updateIcon()
    }

    @objc private func toggleLinks() { cleanLinks.toggle() }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch { NSAlert(error: error).runModal() }
    }

    @objc private func quit() { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) {
        clipboard.restore()
        if let quittingObserver { NSWorkspace.shared.notificationCenter.removeObserver(quittingObserver) }
    }

    @objc private func pasteFromMenu() {
        guard let target = Destination() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(90)) { [weak self] in
            if target.current { self?.paste() }
        }
    }

    @objc private func requestAllApps() {
        NSApp.activate(ignoringOtherApps: true)
        _ = Destination.allAppsAllowed(prompt: true)
    }

    private func explainAccess(_ target: Destination) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Where should Plain be able to paste?"
        alert.informativeText = "You can allow just \(target.name), or approve once for all apps. All-app access lets Plain control your Mac. Plain only acts when you ask it to paste. After approval, press ⌥V again."
        alert.addButton(withTitle: "Allow in All Apps…")
        alert.addButton(withTitle: "Only \(target.name)…")
        alert.addButton(withTitle: "Open Settings…")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn: requestAllApps()
        case .alertSecondButtonReturn: _ = target.hasAccess(prompt: true)
        case .alertThirdButtonReturn:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        default: break
        }
    }

    private func paste() {
        guard let target = Destination() else { return }
        guard target.hasAccess() else { explainAccess(target); return }
        guard target.current else { return }
        if #available(macOS 15.4, *), cleanLinks {
            // Ask the system only for a classification. Ordinary text can stay
            // entirely inside the receiving app on the native menu path.
            let version = NSPasteboard.general.changeCount
            Task { @MainActor in
                let patterns = try? await NSPasteboard.general.detectedPatterns(for: [\.probableWebURL])
                guard target.current, NSPasteboard.general.changeCount == version else { return }
                self.deliver(to: target, removeTracking: patterns?.isEmpty != true)
            }
        } else {
            deliver(to: target, removeTracking: cleanLinks)
        }
    }

    private func deliver(to target: Destination, removeTracking: Bool) {
        let commands = target.commands()
        guard target.current else { return }
        if !removeTracking, let plain = commands.plain, PasteCommands.invoke(plain) { return }
        guard commands.regular != nil || CGPreflightPostEventAccess() else { NSSound.beep(); return }
        do {
            try clipboard.paste(cleanLinks: removeTracking, ifCurrent: { target.current }) {
                if let paste = commands.regular, PasteCommands.invoke(paste) { return true }
                return target.sendCommandV()
            }
        } catch { NSSound.beep() }
    }
}

let app = NSApplication.shared
let delegate = Plain()
app.delegate = delegate
app.run()
