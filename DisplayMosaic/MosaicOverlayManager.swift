import AppKit
import Combine

/// 全画面モザイクオーバーレイの表示・非表示を管理する
final class MosaicOverlayManager {

    static let shared = MosaicOverlayManager()

    @Published private(set) var isActive = false

    private var overlayWindows: [MosaicOverlayWindow] = []
    private let escapeHotKey = EscapeHotKey()

    private init() {}

    func activate() {
        guard !isActive else { return }

        let settings = MosaicSettings.shared

        for screen in NSScreen.screens {
            guard let mosaicImage = ScreenCapture.captureAndApplyMosaic(
                screen: screen,
                type: settings.mosaicType,
                strength: settings.strength
            ) else { continue }

            let window = MosaicOverlayWindow(frame: screen.frame) { [weak self] in self?.deactivate() }
            window.show(image: mosaicImage)
            window.orderFrontRegardless()
            window.makeKey()
            overlayWindows.append(window)
        }

        // 窓がキー入力を失っても（別のアプリに切り替わるなど）Esc で解除できるようにする
        escapeHotKey.start { [weak self] in self?.deactivate() }
        isActive = true
    }

    func deactivate() {
        escapeHotKey.stop()

        for window in overlayWindows {
            window.orderOut(nil)
        }
        overlayWindows.removeAll()

        isActive = false
    }
}
