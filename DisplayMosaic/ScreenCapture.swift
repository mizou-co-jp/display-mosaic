import AppKit

struct ScreenCapture {

    /// 指定されたスクリーンをキャプチャし、モザイク処理した NSImage を返す
    static func captureAndApplyMosaic(
        screen: NSScreen,
        type: MosaicType,
        strength: Double
    ) -> NSImage? {
        guard let cgImage = CGDisplayCreateImage(screen.displayID),
              let output = MosaicFilter.apply(to: cgImage, type: type, strength: strength)
        else { return nil }

        return NSImage(cgImage: output, size: NSSize(width: output.width, height: output.height))
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        let key = NSDeviceDescriptionKey(rawValue: "NSScreenNumber")
        return deviceDescription[key] as? CGDirectDisplayID ?? CGMainDisplayID()
    }
}
