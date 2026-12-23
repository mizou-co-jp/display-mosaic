import AppKit
import Carbon.HIToolbox

// 実際の画面・キー入力・画面収録には触らない。窓は作るだけで表示しない。

var failures = 0
func check(_ name: String, _ ok: Bool, _ detail: String = "") {
    print(ok ? "OK  " : "NG  ", name, detail)
    if !ok { failures += 1 }
}

func whiteImage(width: Int, height: Int) -> CGImage {
    let context = bitmap(width: width, height: height)
    context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}

func bitmap(width: Int, height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// 白でない（黒ずんだ・透けた）画素の数
func darkPixels(_ image: CGImage) -> Int {
    let context = bitmap(width: image.width, height: image.height)
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
    return (0..<(image.width * image.height * 4)).filter { bytes[$0] < 250 }.count
}

@MainActor
final class FakeEnvironment {
    var displays: [Display] = []
    var permission = true
    var captures: [(id: CGDirectDisplayID, finish: CheckedContinuation<CGImage?, Never>)] = []
    var visible: [MosaicOverlayWindow] = []
    var focused: MosaicOverlayWindow?
    var escape: (() -> Void)?

    lazy var manager = MosaicOverlayManager(environment: .init(
        displays: { self.displays },
        capture: { display, _, _, _ in
            await withCheckedContinuation { self.captures.append((display.id, $0)) }
        },
        hasPermission: { self.permission },
        show: { window in if !self.visible.contains(where: { $0 === window }) { self.visible.append(window) } },
        focus: { self.focused = $0 },
        hide: { window in self.visible.removeAll { $0 === window } },
        startEscape: { self.escape = $0 },
        stopEscape: { self.escape = nil }
    ))

    var visibleIDs: [CGDirectDisplayID] { visible.map(\.display.id).sorted() }
    var picturedIDs: [CGDirectDisplayID] {
        visible.filter { $0.overlayView.imageView.image != nil }.map(\.display.id).sorted()
    }

    /// 待っている取り込みを終わらせる。画像を渡さない画面は失敗扱い
    func finishCaptures(succeeding ids: Set<CGDirectDisplayID>) async {
        await settle()
        let pending = captures
        captures = []
        for capture in pending {
            capture.finish.resume(returning: ids.contains(capture.id) ? whiteImage(width: 4, height: 4) : nil)
        }
        await settle()
    }

    func settle() async { try? await Task.sleep(nanoseconds: 50_000_000) }
}

@MainActor
func keyEvent(_ code: Int) -> NSEvent {
    NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                     context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
                     keyCode: UInt16(code))!
}

@MainActor
func runChecks() async {
    // フィルタ: 真っ白な画像は、かけた後も同じ大きさで真っ白なまま
    let source = whiteImage(width: 600, height: 400)
    for type in MosaicType.allCases {
        for strength in [1.0, 30, 100] {
            let output = MosaicFilter.apply(to: source, type: type, strength: strength)!
            let dark = darkPixels(output)
            check("フィルタ \(type.rawValue) \(Int(strength))",
                  output.width == 600 && output.height == 400 && dark == 0,
                  "\(output.width)x\(output.height) 黒ずみ \(dark)")
        }
    }

    let left = Display(id: 1, frame: NSRect(x: 0, y: 0, width: 1440, height: 900))
    let right = Display(id: 2, frame: NSRect(x: 1440, y: 0, width: 1920, height: 1080))

    // 取り込みの前から全画面が覆われ、失敗した画面も板で覆われたまま
    var fake = FakeEnvironment()
    fake.displays = [left, right]
    fake.manager.activate()
    check("取り込み前に全画面を覆う", fake.visibleIDs == [1, 2] && fake.picturedIDs.isEmpty)
    fake.manager.activate()
    await fake.settle()
    check("二重に起動しない", fake.visible.count == 2 && fake.captures.count == 2)
    fake.permission = false
    await fake.finishCaptures(succeeding: [1])
    check("失敗した画面は板で覆ったまま", fake.visibleIDs == [1, 2] && fake.picturedIDs == [1])
    check("許可が無いときは理由を出す",
          fake.visible.map { !$0.overlayView.messageLabel.isHidden } == [false, true])

    // 窓の性質と解除の手段
    let window = fake.visible[0]
    check("キー入力を受け取れる", window.canBecomeKey && window.styleMask.contains(.nonactivatingPanel))
    check("不透明で画面と同じ大きさ",
          window.isOpaque && window.alphaValue == 1 && window.frame == left.frame, "\(window.frame)")
    window.contentView!.layoutSubtreeIfNeeded()
    check("絵が窓いっぱいに広がる", window.overlayView.imageView.frame == window.contentView!.bounds)
    window.keyDown(with: keyEvent(kVK_ANSI_A))
    check("Esc 以外では解除しない", fake.manager.isActive)
    window.keyDown(with: keyEvent(kVK_Escape))
    check("窓の Esc で解除", !fake.manager.isActive && fake.visible.isEmpty && fake.escape == nil)

    fake.manager.activate()
    fake.escape?()
    check("ホットキーの Esc で解除", !fake.manager.isActive && fake.visible.isEmpty)
    fake.manager.activate()
    fake.visible[1].overlayView.dismissButton.performClick(nil)
    check("ボタンで解除", !fake.manager.isActive && fake.visible.isEmpty)
    await fake.finishCaptures(succeeding: [1, 2])

    // 取り込み中に解除してかけ直しても、古い結果は混ざらない
    fake.manager.activate()
    await fake.settle()
    let stale = fake.captures
    fake.captures = []
    fake.manager.deactivate()
    fake.manager.activate()
    stale.forEach { $0.finish.resume(returning: whiteImage(width: 4, height: 4)) }
    await fake.settle()
    check("古い取り込みの結果を使わない", fake.visibleIDs == [1, 2] && fake.picturedIDs.isEmpty)
    await fake.finishCaptures(succeeding: [1, 2])
    check("かけ直した分は絵になる", fake.picturedIDs == [1, 2])
    fake.manager.deactivate()

    // 画面の抜き差し・解像度の変更・復帰
    fake.permission = true
    fake.displays = [left]
    fake.manager.activate()
    await fake.finishCaptures(succeeding: [1])
    fake.displays = [left, right]
    NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
    await fake.settle()
    check("つないだ画面を覆う", fake.visibleIDs == [1, 2] && fake.captures.map(\.id) == [2])
    await fake.finishCaptures(succeeding: [])
    NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
    await fake.settle()
    check("復帰時は失敗した画面だけ取り込み直す", fake.captures.map(\.id) == [2])
    await fake.finishCaptures(succeeding: [2])
    check("取り込み直しで絵になる", fake.picturedIDs == [1, 2])

    let resized = Display(id: 1, frame: NSRect(x: 0, y: 0, width: 1920, height: 1200))
    fake.displays = [resized]
    fake.manager.refresh()
    await fake.settle()
    check("解像度の変更に合わせ、外した画面の窓は片付ける",
          fake.visibleIDs == [1] && fake.visible[0].frame == resized.frame
            && fake.picturedIDs == [1] && fake.captures.map(\.id) == [1])
    await fake.finishCaptures(succeeding: [1])
    fake.displays = []
    fake.manager.refresh()
    fake.displays = [resized]
    fake.manager.refresh()
    check("画面が一度すべて消えても、戻れば覆う", fake.visibleIDs == [1] && fake.manager.isActive)
    await fake.finishCaptures(succeeding: [1])
    fake.manager.deactivate()
    fake.manager.refresh()
    check("解除後の画面変更では何も出さない", fake.visible.isEmpty)

    // 自動モザイクの判定
    check("0 分ではかけない", !IdleMonitor.shouldActivate(idleSeconds: 9999, minutes: 0))
    check("5 分ちょうどでかける",
          IdleMonitor.shouldActivate(idleSeconds: 300, minutes: 5)
            && !IdleMonitor.shouldActivate(idleSeconds: 299, minutes: 5))
    let settings = MosaicSettings.shared
    let monitor = IdleMonitor.shared
    settings.autoMosaicMinutes = 0
    monitor.observeSettings()
    let before = monitor.isMonitoring
    settings.autoMosaicMinutes = 5
    let during = monitor.isMonitoring
    settings.autoMosaicMinutes = 0
    check("設定の変更だけで監視が始まり、止まる", !before && during && !monitor.isMonitoring)

    check("検査で実際の窓を出していない", NSApplication.shared.windows.allSatisfy { !$0.isVisible })
}

Task { @MainActor in
    await runChecks()
    // 検査で書いた設定を残さない（アプリ本体の設定とは保存先が別）
    UserDefaults.standard.removePersistentDomain(forName: ProcessInfo.processInfo.processName)
    UserDefaults.standard.synchronize()
    print(failures == 0 ? "すべて通過" : "\(failures) 件失敗")
    exit(failures == 0 ? 0 : 1)
}
RunLoop.main.run()
