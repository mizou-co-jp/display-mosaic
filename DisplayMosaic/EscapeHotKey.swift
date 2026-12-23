import Carbon.HIToolbox

/// どのアプリが前面でも Esc を受け取るための、一時的なホットキー。
/// アクセシビリティなどの許可は要らない。登録中は Esc が他のアプリに届かなくなるので、
/// モザイクを出している間だけ使う
final class EscapeHotKey {

    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var onPress: (() -> Void)?

    func start(onPress: @escaping () -> Void) {
        stop()
        self.onPress = onPress

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<EscapeHotKey>.fromOpaque(userData).takeUnretainedValue()
                // 処理の途中で自分自身の登録を外さないよう、抜けてから呼ぶ
                DispatchQueue.main.async { hotKey.onPress?() }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
        // "DMsc"
        let id = EventHotKeyID(signature: 0x444D7363, id: 1)
        RegisterEventHotKey(UInt32(kVK_Escape), 0, id, GetApplicationEventTarget(), 0, &hotKey)
    }

    func stop() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
        onPress = nil
    }

    deinit { stop() }
}
