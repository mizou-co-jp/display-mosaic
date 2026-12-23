import AppKit
import Combine

/// 全画面モザイクオーバーレイの表示・非表示を管理する。
///
/// 隠すことを最優先にするため、まず全画面を不透明の板で覆い、取り込めた画面から
/// モザイクの絵に差し替える。取り込みに失敗した画面は板のまま残り、丸見えにならない
@MainActor
final class MosaicOverlayManager {

    /// 画面や入力に触る部分。検査では差し替えて、実際の画面には何も出さない
    struct Environment {
        var displays: () -> [Display]
        var capture: (Display, CGWindowID, MosaicType, Double) async -> CGImage?
        var hasPermission: () -> Bool
        var show: (MosaicOverlayWindow) -> Void
        var focus: (MosaicOverlayWindow) -> Void
        var hide: (MosaicOverlayWindow) -> Void
        var startEscape: (@escaping () -> Void) -> Void
        var stopEscape: () -> Void
    }

    static let shared = MosaicOverlayManager(environment: .live)

    @Published private(set) var isActive = false

    private(set) var overlayWindows: [MosaicOverlayWindow] = []
    private let environment: Environment

    init(environment: Environment) {
        self.environment = environment
    }

    func activate() {
        guard !isActive else { return }
        // 設定のポップオーバーを先に閉じさせるため、窓を出す前に知らせる
        isActive = true

        overlayWindows = environment.displays().map(makeWindow)
        showWindows()
        overlayWindows.forEach(loadMosaic)

        // 窓がキー入力を失っても（別のアプリに切り替わるなど）Esc で解除できるようにする
        environment.startEscape { [weak self] in self?.deactivate() }
    }

    func deactivate() {
        guard isActive else { return }
        environment.stopEscape()

        overlayWindows.forEach(environment.hide)
        overlayWindows.removeAll()

        isActive = false
    }

    private func makeWindow(for display: Display) -> MosaicOverlayWindow {
        MosaicOverlayWindow(display: display) { [weak self] in self?.deactivate() }
    }

    private func showWindows() {
        overlayWindows.forEach(environment.show)
        if let first = overlayWindows.first {
            environment.focus(first)
        }
    }

    private func loadMosaic(for window: MosaicOverlayWindow) {
        let settings = MosaicSettings.shared
        let type = settings.mosaicType
        let strength = settings.strength
        let windowID = CGWindowID(max(window.windowNumber, 0))

        Task {
            let image = await environment.capture(window.display, windowID, type, strength)
            // 取り込み中に解除された（または解除後にかけ直された）窓には何もしない
            guard overlayWindows.contains(where: { $0 === window }) else { return }

            if let image {
                window.show(image: image)
            } else if !environment.hasPermission() {
                window.show(message: NSLocalizedString("screen_recording_required", comment: ""))
            }
        }
    }
}

extension MosaicOverlayManager.Environment {
    @MainActor static var live: Self {
        let escapeHotKey = EscapeHotKey()
        return Self(
            displays: { NSScreen.screens.map { Display(id: $0.displayID, frame: $0.frame) } },
            capture: { await ScreenCapture.captureMosaic(display: $0, below: $1, type: $2, strength: $3) },
            hasPermission: ScreenRecordingPermission.hasPermission,
            show: { $0.orderFrontRegardless() },
            focus: { $0.makeKey() },
            hide: { $0.orderOut(nil) },
            startEscape: escapeHotKey.start,
            stopEscape: escapeHotKey.stop
        )
    }
}
