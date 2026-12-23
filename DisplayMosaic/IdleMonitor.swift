import AppKit
import CoreGraphics
import Combine

/// システムのアイドル時間を監視し、指定時間経過後にモザイクを自動適用する
@MainActor
final class IdleMonitor {

    static let shared = IdleMonitor()

    private static let checkInterval: TimeInterval = 10

    private var timer: Timer?
    private var settingsObserver: AnyCancellable?

    private init() {}

    var isMonitoring: Bool { timer != nil }

    /// 設定の変更に合わせて監視を始める・止める（呼んだ時点の設定もすぐ反映する）
    func observeSettings() {
        // @Published は値が入る前に知らせるので、設定を読み直さず渡された値で決める
        settingsObserver = MosaicSettings.shared.$autoMosaicMinutes
            .map { $0 > 0 }
            .removeDuplicates()
            .sink { [weak self] enabled in
                if enabled {
                    self?.startMonitoring()
                } else {
                    self?.stopMonitoring()
                }
            }
    }

    /// 0 分は「しない」。放置時間が何秒でもかけない
    nonisolated static func shouldActivate(idleSeconds: TimeInterval, minutes: Double) -> Bool {
        minutes > 0 && idleSeconds >= minutes * 60
    }

    private func startMonitoring() {
        stopMonitoring()

        let timer = Timer(timeInterval: Self.checkInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIdleTime() }
        }
        // メニューや案内の表示中も止まらないように .common で動かす
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    private func checkIdleTime() {
        guard !MosaicOverlayManager.shared.isActive else { return }

        let idleSeconds = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState,
            eventType: CGEventType(rawValue: ~0)!
        )

        if Self.shouldActivate(idleSeconds: idleSeconds, minutes: MosaicSettings.shared.autoMosaicMinutes) {
            MosaicOverlayManager.shared.activate()
        }
    }
}
