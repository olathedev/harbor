import SwiftUI
import AppKit

// MARK: - Popover

struct HarborView: View {
    @ObservedObject var store: PortStore
    @State private var query = ""
    @State private var showOther = false

    private func matches(_ list: [Listener]) -> [Listener] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return list }
        return list.filter {
            String($0.port).contains(q)
                || $0.displayName.lowercased().contains(q)
                || $0.command.lowercased().contains(q)
                || ($0.framework?.lowercased().contains(q) ?? false)
                || $0.cwd.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Header(store: store)
            SearchField(text: $query)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            Divider()
            ViewThatFits(in: .vertical) {
                content
                ScrollView(showsIndicators: false) { content }
            }
            .frame(maxHeight: 420)
        }
        .frame(width: 340)
        .overlay(alignment: .bottom) {
            if let t = store.toast {
                ToastView(toast: t)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.toast)
    }

    private var content: some View {
        let dev = matches(store.dev)
        let other = matches(store.other)
        return VStack(alignment: .leading, spacing: 1) {
            if dev.isEmpty {
                EmptyState(searching: !query.isEmpty)
            } else {
                ForEach(dev) { PortRow(listener: $0, store: store) }
            }
            if !other.isEmpty {
                OtherSection(list: other, expanded: $showOther, store: store)
            }
        }
        .padding(6)
    }
}

// MARK: - Header

struct Header: View {
    @ObservedObject var store: PortStore
    @State private var turns = 0.0

    var body: some View {
        HStack(spacing: 6) {
            Text("Harbor").font(.system(size: 13, weight: .semibold))
            Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer()
            IconButton(symbol: "arrow.clockwise", help: "Refresh", size: 22) {
                store.refresh()
                withAnimation(.easeInOut(duration: 0.5)) { turns += 1 }
            }
            .rotationEffect(.degrees(turns * 360))

            Menu {
                Toggle("Launch at Login", isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }))
                Button("Stop All Dev Servers…") { store.killAllDev() }
                    .disabled(store.dev.isEmpty)
                Divider()
                Button("Quit Harbor") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(width: 22, height: 22)
            .help("More")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private var subtitle: String {
        let n = store.dev.count
        return n == 0 ? "nothing running" : "\(n) running"
    }
}

struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            TextField("Filter", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

// MARK: - Rows

/// One compact line per port. Actions replace the metadata on hover.
struct PortRow: View {
    let listener: Listener
    @ObservedObject var store: PortStore
    var muted = false
    @State private var hover = false
    @State private var confirmKill = false

    var body: some View {
        let l = listener
        HStack(spacing: 10) {
            Text(verbatim: String(l.port))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(muted ? Color.secondary : Color.primary)
                .frame(width: 42, alignment: .leading)

            Text(l.displayName)
                .font(.system(size: 13))
                .foregroundStyle(muted ? Color.secondary : Color.primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)

            if !muted, let fw = l.framework {
                Text(fw)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if hover || confirmKill {
                HStack(spacing: 0) {
                    IconButton(symbol: "arrow.up.right", help: "Open in browser", size: 22) { store.open(l) }
                    if !muted {
                        IconButton(symbol: "eye", help: "Preview", size: 22) { store.preview(l) }
                        IconButton(symbol: "doc.on.doc", help: "Copy URL", size: 22) { store.copy(l) }
                    }
                    KillButton(confirm: $confirmKill, size: 22) { force in store.kill(l, force: force) }
                }
            } else {
                HStack(spacing: 5) {
                    if l.isExposed {
                        Image(systemName: "network")
                            .help("Reachable from other devices on your network")
                    }
                    if !muted, let up = l.uptimeText { Text(up) }
                }
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .monospacedDigit()
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(hover ? Color.primary.opacity(0.07) : Color.clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { store.open(l) }
        .contextMenu { ListenerMenu(listener: l, store: store) }
        .help(tooltip)
    }

    private var tooltip: String {
        let l = listener
        var lines = ["\(l.command) · pid \(l.pid)"]
        if !l.shortPath.isEmpty { lines.append(l.shortPath) }
        lines.append(l.fullCommand)
        return lines.joined(separator: "\n")
    }
}

struct IconButton: View {
    let symbol: String
    var help: String
    var size: CGFloat = 24
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(hover ? Color.primary : Color.secondary)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(hover ? Color.primary.opacity(0.08) : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

/// First click arms it, second click stops the server. ⌥-click force kills straight away.
struct KillButton: View {
    @Binding var confirm: Bool
    var size: CGFloat = 24
    let action: (_ force: Bool) -> Void
    @State private var hover = false

    var body: some View {
        Button {
            let force = NSEvent.modifierFlags.contains(.option)
            if confirm || force {
                confirm = false
                action(force)
            } else {
                confirm = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { confirm = false }
            }
        } label: {
            Group {
                if confirm {
                    Text("Stop")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .frame(height: 20)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.red))
                        .padding(.leading, 2)
                } else {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(hover ? Color.red : Color.secondary)
                        .frame(width: size, height: size)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(hover ? Color.red.opacity(0.12) : Color.clear))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(confirm ? "Click again to stop" : "Stop (⌥-click to force kill)")
        .onHover { hover = $0 }
    }
}

struct ListenerMenu: View {
    let listener: Listener
    let store: PortStore

    var body: some View {
        Button("Open in Browser") { store.open(listener) }
        Button("Preview") { store.preview(listener) }
        Button("Copy URL") { store.copy(listener) }
        Button("Copy PID") { store.copyText(String(listener.pid)) }
        if !listener.cwd.isEmpty {
            Button("Reveal Folder in Finder") { store.reveal(listener) }
        }
        Divider()
        Button("Stop") { store.kill(listener) }
        Button("Force Kill") { store.kill(listener, force: true) }
    }
}

// MARK: - Other listeners

struct OtherSection: View {
    let list: [Listener]
    @Binding var expanded: Bool
    @ObservedObject var store: PortStore

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                    Text("Other")
                    Text(verbatim: String(list.count)).foregroundStyle(.tertiary)
                    Spacer()
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .frame(height: 26)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            if expanded {
                ForEach(list) { PortRow(listener: $0, store: store, muted: true) }
            }
        }
    }
}

// MARK: - Bits

struct EmptyState: View {
    let searching: Bool

    var body: some View {
        Text(searching ? "No matches" : "No dev servers running")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
    }
}

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 6) {
            if toast.isError {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
            Text(toast.text).lineLimit(2)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08)))
        .padding(.horizontal, 12)
    }
}
