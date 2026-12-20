import Carbon

// Register a single chord with the system. No event tap or input monitoring.
final class Shortcut {
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    private static let signature: OSType = 0x506C616E

    init(action: @escaping () -> Void) {
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let context, let event,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size,
                    nil, &id) == noErr, id.signature == Shortcut.signature, id.id == 1
            else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue().action()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    var active: Bool { key != nil }

    @discardableResult
    func register() -> Bool {
        guard handler != nil else { return false }
        if active { return true }
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        return RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(optionKey), id,
                                   GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &key) == noErr
    }

    deinit {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
    }
}
