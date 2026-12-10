import AppKit
import SwiftUI

// `Harbor --list` prints what the app sees, then exits. Handy for debugging.
if CommandLine.arguments.contains("--list") {
    for l in PortScanner.scan() {
        let kind = l.isDev ? "dev  " : "other"
        print("\(kind) :\(l.port)\t\(l.command)\tpid \(l.pid)\t\(l.projectName)\t\(l.framework ?? "")")
    }
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let store = PortStore()
    let popover = NSPopover()
    var statusItem: NSStatusItem!
    var demoWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "ferry.fill", accessibilityDescription: "Harbor")
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        let host = NSHostingController(rootView: HarborView(store: store))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        store.onUpdate = { [weak self] list in self?.updateBadge(list) }
        store.closePopover = { [weak self] in self?.popover.performClose(nil) }
        store.refresh()
        store.setInterval(8)

        // `--window` shows the same view in a normal window (for screenshots).
        if CommandLine.arguments.contains("--window") {
            let w = NSWindow(contentViewController: NSHostingController(rootView: HarborView(store: store)))
            w.title = "Harbor"
            w.center()
            w.makeKeyAndOrderFront(nil)
            demoWindow = w
        }
    }

    func updateBadge(_ list: [Listener]) {
        let n = list.filter(\.isDev).count
        statusItem.button?.attributedTitle = NSAttributedString(
            string: n > 0 ? " \(n)" : "",
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)])
    }

    @objc func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        guard let button = statusItem.button else { return }
        store.refresh()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        store.setInterval(2)
    }

    func popoverDidClose(_ notification: Notification) {
        store.setInterval(8)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
