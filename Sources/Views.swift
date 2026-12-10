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
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            Divider().opacity(0.6)
            ViewThatFits(in: .vertical) {
                content
                ScrollView(showsIndicators: false) { content }
            }
            .frame(maxHeight: 460)
            Footer()
        }
        .frame(width: 380)
        .overlay(alignment: .bottom) {
            if let t = store.toast {
                ToastView(toast: t)
                    .padding(.bottom, 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.toast)
    }

    private var content: some View {
        let dev = matches(store.dev)
        let other = matches(store.other)
        return VStack(spacing: 8) {
            if dev.isEmpty {
                EmptyState(searching: !query.isEmpty)
            } else {
                ForEach(dev) { ServerCard(listener: $0, store: store) }
            }
            if !other.isEmpty {
                OtherSection(list: other, expanded: $showOther, store: store)
            }
        }
        .padding(12)
    }
}

// MARK: - Header

struct Header: View {
    @ObservedObject var store: PortStore
    @State private var turns = 0.0

    var body: some View {
        HStack(spacing: 10) {
            AppMark(size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("Harbor").font(.system(size: 15, weight: .bold, design: .rounded))
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            IconButton(symbol: "arrow.clockwise", help: "Refresh") {
                store.refresh()
                withAnimation(.easeInOut(duration: 0.6)) { turns += 1 }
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
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More")
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private var subtitle: String {
        let n = store.dev.count
        return n == 0 ? "All quiet in the harbor" : "\(n) dev server\(n == 1 ? "" : "s") running"
    }
}

struct AppMark: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.31, green: 0.86, blue: 0.86), Color(red: 0.09, green: 0.50, blue: 0.93), Color(red: 0.05, green: 0.24, blue: 0.62)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "ferry.fill")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: Color.blue.opacity(0.3), radius: 4, y: 2)
    }
}

struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search ports, projects, frameworks", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.06)))
    }
}

// MARK: - Dev server card

struct ServerCard: View {
    let listener: Listener
    @ObservedObject var store: PortStore
    @State private var hover = false
    @State private var confirmKill = false

    var body: some View {
        let l = listener
        HStack(spacing: 12) {
            PortBadge(port: l.port, tint: l.tint)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(l.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let fw = l.framework { Chip(text: fw, tint: l.tint) }
                }
                HStack(spacing: 4) {
                    if l.isExposed {
                        Image(systemName: "wifi").help("Reachable from other devices on your network")
                    }
                    Text(detail)
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: 4)
            if hover || confirmKill {
                HStack(spacing: 0) {
                    IconButton(symbol: "arrow.up.right.square", help: "Open in browser") { store.open(l) }
                    IconButton(symbol: "eye", help: "Preview") { store.preview(l) }
                    IconButton(symbol: "doc.on.doc", help: "Copy URL") { store.copy(l) }
                    KillButton(confirm: $confirmKill) { force in store.kill(l, force: force) }
                }
                .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                LiveDot()
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(hover ? 0.09 : 0.045)))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06)))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
        .onTapGesture { store.open(l) }
        .contextMenu { ListenerMenu(listener: l, store: store) }
        .help(l.shortPath.isEmpty ? l.fullCommand : "\(l.shortPath)\n\(l.fullCommand)")
    }

    private var detail: String {
        [listener.command, "pid \(listener.pid)", listener.uptimeText.map { "up \($0)" }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

struct PortBadge: View {
    let port: Int
    let tint: Color

    var body: some View {
        Text(verbatim: String(port))
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
            .frame(width: 60, height: 38)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tint.gradient))
            .shadow(color: tint.opacity(0.35), radius: 4, y: 2)
    }
}

struct Chip: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.15)))
            .fixedSize()
    }
}

struct LiveDot: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle().fill(Color.green.opacity(0.4))
                .frame(width: 16, height: 16)
                .scaleEffect(pulse ? 1 : 0.4)
                .opacity(pulse ? 0 : 1)
            Circle().fill(Color.green).frame(width: 7, height: 7)
        }
        .frame(width: 26, height: 26)
        .onAppear {
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { pulse = true }
        }
        .help("Listening")
    }
}

struct IconButton: View {
    let symbol: String
    var help: String
    var tint: Color = .accentColor
    var size: CGFloat = 26
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hover ? tint : Color.secondary)
                .frame(width: size, height: size)
                .background(Circle().fill(hover ? tint.opacity(0.15) : Color.clear))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

/// First click arms it, second click stops the server. ⌥-click force kills straight away.
struct KillButton: View {
    @Binding var confirm: Bool
    var size: CGFloat = 26
    let action: (_ force: Bool) -> Void
    @State private var hover = false

    var body: some View {
        Button {
            let force = NSEvent.modifierFlags.contains(.option)
            if confirm || force {
                confirm = false
                action(force)
            } else {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { confirm = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation(.easeOut(duration: 0.2)) { confirm = false }
                }
            }
        } label: {
            Group {
                if confirm {
                    Text("Stop")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 22)
                        .background(Capsule().fill(Color.red.gradient))
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(hover ? Color.red : Color.secondary)
                        .frame(width: size, height: size)
                        .background(Circle().fill(hover ? Color.red.opacity(0.15) : Color.clear))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(confirm ? "Click again to stop" : "Stop server (⌥-click to force kill)")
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
        VStack(spacing: 2) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                    Text("Other listeners").font(.system(size: 11, weight: .semibold))
                    Text(verbatim: String(list.count))
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                    Spacer()
                    Text("apps & system").font(.system(size: 10)).foregroundStyle(.tertiary)
                }
                .foregroundStyle(.secondary)
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            if expanded {
                ForEach(list) { CompactRow(listener: $0, store: store) }
            }
        }
    }
}

struct CompactRow: View {
    let listener: Listener
    @ObservedObject var store: PortStore
    @State private var hover = false
    @State private var confirmKill = false

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: String(listener.port))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(width: 46, alignment: .leading)
            Text(listener.command)
                .font(.system(size: 12))
                .lineLimit(1)
            if !listener.projectName.isEmpty, listener.projectName != listener.command {
                Text(listener.projectName)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if hover || confirmKill {
                IconButton(symbol: "arrow.up.right.square", help: "Open in browser", size: 22) { store.open(listener) }
                KillButton(confirm: $confirmKill, size: 22) { force in store.kill(listener, force: force) }
            }
        }
        .frame(height: 28)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(hover ? 0.07 : 0)))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .contextMenu { ListenerMenu(listener: listener, store: store) }
        .help(listener.fullCommand)
    }
}

// MARK: - Bits

struct EmptyState: View {
    let searching: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: searching ? "magnifyingglass" : "sailboat.fill")
                .font(.system(size: 30))
                .foregroundStyle(LinearGradient(
                    colors: [Color(red: 0.31, green: 0.86, blue: 0.86), Color(red: 0.09, green: 0.50, blue: 0.93)],
                    startPoint: .top, endPoint: .bottom))
            Text(searching ? "No matches" : "Calm waters")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            Text(searching ? "Try a port number or a project name." : "No dev servers running right now.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct Footer: View {
    var body: some View {
        Text("Click to open · Hover for actions · ⌥ force kills")
            .font(.system(size: 10))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.03))
    }
}

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(toast.isError ? Color.orange : Color.green)
            Text(toast.text)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
        .padding(.horizontal, 16)
    }
}
