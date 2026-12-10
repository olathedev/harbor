import Foundation
import SwiftUI

/// One process listening on one TCP port.
struct Listener: Identifiable, Hashable {
    let port: Int
    let pid: Int32
    let command: String
    let address: String
    var cwd = ""
    var fullCommand = ""
    var uptime: TimeInterval?

    var id: String { "\(pid):\(port)" }
    var url: URL { URL(string: "http://localhost:\(port)")! }

    /// The folder the process was started from, which usually names the project.
    var projectName: String {
        guard !cwd.isEmpty, cwd != "/" else { return "" }
        if cwd == NSHomeDirectory() { return "~" }
        return (cwd as NSString).lastPathComponent
    }

    var displayName: String {
        projectName.isEmpty || projectName == "~" ? command : projectName
    }

    var shortPath: String { cwd.replacingOccurrences(of: NSHomeDirectory(), with: "~") }

    /// Listening on all interfaces, so other devices on the network can reach it.
    var isExposed: Bool { ["*", "0.0.0.0", "[::]"].contains(address) }

    var tint: Color { Palette.color(for: displayName) }

    var uptimeText: String? {
        guard let uptime else { return nil }
        let m = Int(uptime) / 60, h = m / 60, d = h / 24
        if d > 0 { return "\(d)d \(h % 24)h" }
        if h > 0 { return "\(h)h \(m % 60)m" }
        if m > 0 { return "\(m)m" }
        return "just now"
    }

    /// A best guess at the framework, read from the command line.
    var framework: String? {
        let c = fullCommand.lowercased()
        for (needle, label) in Listener.frameworks where c.contains(needle) { return label }
        switch command {
        case "node": return "Node"
        case "bun": return "Bun"
        case "deno": return "Deno"
        case "python", "python3", "Python": return "Python"
        case "ruby": return "Ruby"
        case "java": return "Java"
        case "php": return "PHP"
        default: return nil
        }
    }

    /// Dev servers get cards; everything else goes under "Other listeners".
    var isDev: Bool {
        if Listener.devCommands.contains(command) { return true }
        if Listener.systemCommands.contains(command) || command.contains("Helper") { return false }
        return port >= 1024 && port <= 9999
    }

    static let frameworks: [(String, String)] = [
        ("next-server", "Next.js"), ("next dev", "Next.js"), ("/next/", "Next.js"),
        ("vite", "Vite"), ("react-scripts", "CRA"), ("expo start", "Expo"), ("/expo/", "Expo"),
        ("astro", "Astro"), ("nuxt", "Nuxt"), ("svelte", "SvelteKit"), ("remix", "Remix"),
        ("storybook", "Storybook"), ("parcel", "Parcel"), ("webpack", "Webpack"),
        ("nest start", "NestJS"), ("nodemon", "nodemon"), ("ts-node", "ts-node"),
        ("manage.py", "Django"), ("flask", "Flask"), ("uvicorn", "Uvicorn"), ("gunicorn", "Gunicorn"),
        ("http.server", "Python"), ("rails", "Rails"), ("puma", "Puma"),
        ("postgres", "Postgres"), ("redis", "Redis"), ("mongod", "MongoDB"), ("mysqld", "MySQL"),
        ("docker", "Docker"), ("ollama", "Ollama"),
    ]

    static let devCommands: Set<String> = [
        "node", "bun", "deno", "python", "python3", "Python", "ruby", "java", "php", "go",
        "postgres", "mysqld", "redis-server", "mongod", "nginx", "httpd", "caddy",
        "com.docker.backend", "docker", "vpnkit", "ollama", "beam.smp", "dotnet",
        "uvicorn", "gunicorn", "puma", "rails", "esbuild", "vite", "next-server",
    ]

    static let systemCommands: Set<String> = [
        "ControlCenter", "rapportd", "sharingd", "AirPlayXPCHelper", "Spotify",
        "claude", "Claude", "Dropbox", "Raycast", "Figma", "Slack", "Discord",
        "remoted", "launchd", "mDNSResponder", "identityservicesd",
    ]
}

enum Palette {
    static let colors: [Color] = [.blue, .purple, .pink, .orange, .teal, .indigo, .mint, .cyan, .green]

    /// Stable across launches, so a project keeps its color.
    static func color(for name: String) -> Color {
        var h: UInt32 = 5381
        for b in name.utf8 { h = (h &* 33) &+ UInt32(b) }
        return colors[Int(h % UInt32(colors.count))]
    }
}

struct Toast: Equatable {
    let id = UUID()
    let text: String
    let isError: Bool
}
