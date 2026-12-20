import AppKit
import Carbon

struct Destination {
    let pid: pid_t
    let bundleID: String
    let name: String

    init?() {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier, app.processIdentifier != getpid() else { return nil }
        pid = app.processIdentifier
        bundleID = id
        name = app.localizedName ?? id
    }

    var current: Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }

    func hasAccess(prompt: Bool = false) -> Bool {
        var options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        if #available(macOS 27.3, *) {
            // Respect a narrower grant when available.
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = bundleID
        }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func allAppsAllowed(prompt: Bool = false) -> Bool {
        var options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = kAXTrustedCheckTargetAllApplications
        }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    // Direct menu actions work with per-app consent, without monitoring keystrokes.
    func commands() -> PasteCommands {
        PasteCommands(pid: pid)
    }

    func sendCommandV() -> Bool {
        guard current, CGPreflightPostEventAccess(),
              let source = CGEventSource(stateID: .privateState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return false }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.postToPid(pid)
        up.postToPid(pid)
        return true
    }
}

struct PasteCommands {
    let plain: AXUIElement?
    let regular: AXUIElement?

    init(pid: pid_t) {
        func value(_ e: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            AXUIElementCopyAttributeValue(e, key as CFString, &result)
            return result
        }
        func children(_ e: AXUIElement) -> [AXUIElement] {
            value(e, kAXChildrenAttribute) as? [AXUIElement] ?? []
        }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        guard let bar = value(app, kAXMenuBarAttribute),
              CFGetTypeID(bar) == AXUIElementGetTypeID(),
              let edit = children(bar as! AXUIElement).first(where: {
                  value($0, kAXTitleAttribute) as? String == "Edit"
              }), let menu = children(edit).first else {
            plain = nil
            regular = nil
            return
        }
        let names: Set<String> = ["Paste as Text", "Paste as Plain Text",
                                  "Paste and Match Style", "Paste and Match Formatting",
                                  "Paste Without Formatting", "Paste without Formatting"]
        var native: AXUIElement?
        var paste: AXUIElement?
        for entry in children(menu) {
            guard let title = value(entry, kAXTitleAttribute) as? String,
                  title == "Paste" || names.contains(title),
                  value(entry, kAXEnabledAttribute) as? Bool == true else { continue }
            if title == "Paste" { paste = entry } else { native = entry }
            if paste != nil && native != nil { break }
        }
        plain = native
        regular = paste
    }

    static func invoke(_ command: AXUIElement) -> Bool {
        let result = AXUIElementPerformAction(command, kAXPressAction as CFString)
        // A timeout may mean the recipient is already processing the action.
        // Never issue a second paste in that case.
        return result == .success || result == .cannotComplete
    }
}
