import AppKit
import Carbon

@main struct TestHotkey {
    static func main() {
        _ = NSApplication.shared
        var calls = 0
        let shortcut = Shortcut { calls += 1 }
        var event: EventRef?
        precondition(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed),
                                 0, 0, &event) == noErr)
        var id = EventHotKeyID(signature: 0x506C616E, id: 1)
        precondition(SetEventParameter(event, EventParamName(kEventParamDirectObject),
                                       EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id) == noErr)
        withExtendedLifetime(shortcut) {
            precondition(SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr)
            precondition(calls == 1)
        }
        ReleaseEvent(event)
        print("Passed in-process hotkey dispatch without sending keys to the desktop.")
    }
}
