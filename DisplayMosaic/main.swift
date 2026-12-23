import AppKit

private let appDelegate = MainActor.assumeIsolated { AppDelegate() }

let app = NSApplication.shared
app.delegate = appDelegate
app.run()
