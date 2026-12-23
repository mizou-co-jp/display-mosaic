import AppKit
import Carbon.HIToolbox

/// 画面全体を覆うモザイクオーバーレイウィンドウ。
///
/// `.nonactivatingPanel` にしているので、他のアプリが前面のままでもキー入力を受け取れる。
/// 前面のアプリを切り替えないため、解除すると元のアプリの操作へそのまま戻る
final class MosaicOverlayWindow: NSPanel {

    let display: Display
    let overlayView = MosaicOverlayView()

    private let onDismiss: () -> Void

    init(display: Display, onDismiss: @escaping () -> Void) {
        self.display = display
        self.onDismiss = onDismiss
        super.init(
            contentRect: display.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        // 開いたままのメニューやポップオーバーも隠れる高さ
        level = .screenSaver
        isOpaque = true
        hasShadow = false
        ignoresMouseEvents = false
        hidesOnDeactivate = false
        // 案内（モーダル）の表示中にかかっても解除できるようにする
        worksWhenModal = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // 絵が入るまで（入らなければずっと）この色の板として画面を隠す
        backgroundColor = .darkGray

        overlayView.dismissButton.target = self
        overlayView.dismissButton.action = #selector(dismiss)
        contentView = overlayView
    }

    // 枠なしの窓は既定でキー入力を受け取れず、Esc が届かない
    override var canBecomeKey: Bool { true }

    // メニューバーの分だけ下げられないようにする
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func keyDown(with event: NSEvent) {
        // Esc 以外は捨てる（隠れているアプリにも渡さない）
        if event.keyCode == UInt16(kVK_Escape) {
            dismiss()
        }
    }

    func show(image: CGImage) {
        overlayView.imageView.image = NSImage(cgImage: image, size: display.frame.size)
        overlayView.messageLabel.isHidden = true
    }

    /// 取り込めなかった理由を板の上に出す
    func show(message: String) {
        overlayView.messageLabel.stringValue = message
        overlayView.messageLabel.isHidden = false
    }

    @objc private func dismiss() {
        onDismiss()
    }
}

/// モザイクの絵と、マウスを動かしたときだけ現れる解除ボタン
final class MosaicOverlayView: NSView {

    let imageView = NSImageView()
    let messageLabel = NSTextField(labelWithString: "")
    let dismissButton = DismissButton(
        title: NSLocalizedString("dismiss_mosaic_button", comment: ""),
        target: nil,
        action: nil
    )

    private static let buttonDuration: TimeInterval = 4

    init() {
        super.init(frame: .zero)

        imageView.imageScaling = .scaleAxesIndependently
        imageView.autoresizingMask = [.width, .height]
        addSubview(imageView)

        messageLabel.font = .systemFont(ofSize: 20)
        messageLabel.textColor = .white
        messageLabel.isHidden = true
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(messageLabel)

        dismissButton.bezelStyle = .rounded
        dismissButton.controlSize = .large
        dismissButton.refusesFirstResponder = true
        dismissButton.isHidden = true
        dismissButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(dismissButton)

        NSLayoutConstraint.activate([
            messageLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            messageLabel.bottomAnchor.constraint(equalTo: dismissButton.topAnchor, constant: -24),
            dismissButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            dismissButton.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === dismissButton ? hit : (hit == nil ? nil : self)
    }

    override func mouseMoved(with event: NSEvent) { revealButton() }
    override func mouseDown(with event: NSEvent) { revealButton() }

    private func revealButton() {
        dismissButton.isHidden = false
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideButton), object: nil)
        perform(#selector(hideButton), with: nil, afterDelay: Self.buttonDuration)
    }

    @objc private func hideButton() {
        dismissButton.isHidden = true
    }
}

/// キー入力を持たない側の画面でも、1 回のクリックで押せるボタン
final class DismissButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
