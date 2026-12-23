import AppKit
import ScreenCaptureKit

/// 覆う対象の画面
struct Display: Equatable {
    let id: CGDirectDisplayID
    let frame: NSRect
}

enum ScreenCapture {

    /// 画面を取り込み、モザイク処理した画像を返す。取り込めなければ nil。
    ///
    /// 先に覆ってから取り込むので、このアプリの窓は写さない。
    /// - Parameter overlayWindowID: 覆っている窓。macOS 13 ではこの窓より下だけを取り込む
    static func captureMosaic(
        display: Display,
        below overlayWindowID: CGWindowID,
        type: MosaicType,
        strength: Double
    ) async -> CGImage? {
        let captured: CGImage?
        if #available(macOS 14.0, *) {
            captured = await captureWithScreenCaptureKit(displayID: display.id)
        } else {
            captured = CGWindowListCreateImage(
                CGDisplayBounds(display.id),
                .optionOnScreenBelowWindow,
                overlayWindowID,
                .bestResolution
            )
        }
        guard let captured else { return nil }
        return MosaicFilter.apply(to: captured, type: type, strength: strength)
    }

    @available(macOS 14.0, *)
    private static func captureWithScreenCaptureKit(displayID: CGDirectDisplayID) async -> CGImage? {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.displayID == displayID }) else { return nil }

            let ownApps = content.applications.filter { $0.processID == getpid() }
            // 自分の窓を除けないと、覆っている板そのものが写る
            guard !ownApps.isEmpty else { return nil }

            let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.width = Int(filter.contentRect.width * CGFloat(filter.pointPixelScale))
            configuration.height = Int(filter.contentRect.height * CGFloat(filter.pointPixelScale))
            configuration.showsCursor = false

            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        } catch {
            NSLog("画面を取り込めませんでした: %@", error.localizedDescription)
            return nil
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        let key = NSDeviceDescriptionKey(rawValue: "NSScreenNumber")
        return deviceDescription[key] as? CGDirectDisplayID ?? CGMainDisplayID()
    }
}
