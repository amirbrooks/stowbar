import Carbon.HIToolbox
import Foundation

final class GlobalHotKeyController {
    private let signature = OSType(0x53545044) // STPD
    private let hotKeyID: UInt32

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var eventHandlerInstalled = false
    private let performAction: @Sendable () async -> Void

    init(hotKeyID: UInt32, action: @escaping @MainActor () -> Void) {
        self.hotKeyID = hotKeyID
        self.performAction = {
            await MainActor.run {
                action()
            }
        }
        installEventHandler()
    }

    deinit {
        unregisterCurrentHotKey()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    @discardableResult
    func updateShortcut(_ shortcut: ShortcutBinding?) -> Bool {
        unregisterCurrentHotKey()

        guard eventHandlerInstalled else {
            return false
        }

        guard let shortcut else {
            return true
        }

        let registeredHotKeyID = EventHotKeyID(
            signature: signature,
            id: hotKeyID
        )

        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            registeredHotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status != noErr {
            hotKeyRef = nil
            return false
        }

        return true
    }

    func clear() {
        unregisterCurrentHotKey()
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else {
                    return OSStatus(eventNotHandledErr)
                }

                var pressedHotKeyID = EventHotKeyID()
                let result = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &pressedHotKeyID
                )

                guard result == noErr else {
                    return result
                }

                let controller = Unmanaged<GlobalHotKeyController>
                    .fromOpaque(userData)
                    .takeUnretainedValue()

                return controller.handle(pressedHotKeyID)
            },
            1,
            &eventType,
            selfPointer,
            &eventHandlerRef
        )

        guard installStatus == noErr else {
            return
        }

        eventHandlerInstalled = true
    }

    private func unregisterCurrentHotKey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private nonisolated func handle(_ pressedHotKeyID: EventHotKeyID) -> OSStatus {
        guard pressedHotKeyID.signature == signature, pressedHotKeyID.id == hotKeyID else {
            return OSStatus(eventNotHandledErr)
        }

        let performAction = self.performAction
        Task {
            await performAction()
        }

        return noErr
    }
}
