import AppKit
import SwiftUI
import ServiceManagement

final class PortStore: ObservableObject {
    @Published private(set) var listeners: [Listener] = [] {
        didSet { onUpdate?(listeners) }
    }
    @Published var toast: Toast?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    var onUpdate: (([Listener]) -> Void)?
    var closePopover: (() -> Void)?

    private let queue = DispatchQueue(label: "harbor.scan")
    private var timer: Timer?

    var dev: [Listener] { listeners.filter(\.isDev) }
    var other: [Listener] { listeners.filter { !$0.isDev } }

    func refresh() {
        queue.async {
            let found = PortScanner.scan()
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.2)) { self.listeners = found }
            }
        }
    }

    func setInterval(_ seconds: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in self?.refresh() }
    }

    // MARK: Actions

    func open(_ l: Listener) {
        closePopover?()
        NSWorkspace.shared.open(l.url)
    }

    func preview(_ l: Listener) {
        closePopover?()
        PreviewController.shared.show(l)
    }

    func copy(_ l: Listener) {
        copyText(l.url.absoluteString)
        show("Copied \(l.url.absoluteString)")
    }

    func copyText(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    func reveal(_ l: Listener) {
        closePopover?()
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: l.cwd)
    }

    func kill(_ l: Listener, force: Bool = false) {
        if Darwin.kill(l.pid, force ? SIGKILL : SIGTERM) != 0 {
            let reason = errno == EPERM
                ? "\(l.command) belongs to another user, so Harbor can't stop it."
                : "Couldn't stop \(l.command): \(String(cString: strerror(errno)))"
            show(reason, error: true)
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { listeners.removeAll { $0.pid == l.pid } }
            show("\(force ? "Force killed" : "Stopped") \(l.displayName) on :\(l.port)")
        }
        // If it ignored the signal, the next scan brings it back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.refresh() }
    }

    func killAllDev() {
        let targets = dev
        guard !targets.isEmpty else { return }
        closePopover?()
        let alert = NSAlert()
        alert.messageText = "Stop \(targets.count) dev server\(targets.count == 1 ? "" : "s")?"
        alert.informativeText = targets.map { ":\($0.port)  \($0.displayName)" }.joined(separator: "\n")
        alert.addButton(withTitle: "Stop All")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for pid in Set(targets.map(\.pid)) { Darwin.kill(pid, SIGTERM) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self.refresh() }
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            show("Couldn't change Launch at Login: \(error.localizedDescription)", error: true)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func show(_ text: String, error: Bool = false) {
        let t = Toast(text: text, isError: error)
        toast = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            if self?.toast == t { self?.toast = nil }
        }
    }
}
