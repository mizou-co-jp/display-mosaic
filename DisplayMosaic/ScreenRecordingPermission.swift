import AppKit
import CoreGraphics

enum ScreenRecordingPermission {

    private static let didRequestKey = "didRequestScreenCaptureAccess"

    /// 許可が無ければ求める。初回はシステムの確認、2 回目以降は設定画面への案内を出す
    /// （システムの確認は一度しか出ないため）
    static func requestIfNeeded() {
        guard !hasPermission() else { return }

        if !UserDefaults.standard.bool(forKey: didRequestKey) {
            UserDefaults.standard.set(true, forKey: didRequestKey)
            CGRequestScreenCaptureAccess()
            return
        }

        let alert = NSAlert()
        alert.messageText = NSLocalizedString("screen_recording_required", comment: "")
        alert.informativeText = NSLocalizedString("screen_recording_description", comment: "")
        alert.alertStyle = .warning
        alert.addButton(withTitle: NSLocalizedString("open_system_settings", comment: ""))
        alert.addButton(withTitle: NSLocalizedString("later", comment: ""))

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            openScreenRecordingSettings()
        }
    }

    /// 確認の画面を出さずに、許可の有無だけを調べる。
    /// 試しに取り込む方法は、許可が無くても壁紙だけの画像が返るので判定に使えない
    static func hasPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    private static func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
