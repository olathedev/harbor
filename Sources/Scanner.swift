import Foundation

enum Shell {
    static func run(_ path: String, _ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return "" }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

enum PortScanner {
    static func scan() -> [Listener] {
        // -F pcn: machine-readable output, one field per line (p=pid, c=command, n=address:port).
        let raw = Shell.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcn"])
        var result: [Listener] = []
        var seen = Set<String>()
        var pid: Int32 = 0
        var cmd = ""
        for line in raw.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = String(line.dropFirst())
            switch tag {
            case "p": pid = Int32(value) ?? 0
            case "c": cmd = value
            case "n":
                // "*:3000", "127.0.0.1:5432", "[::1]:8080"
                guard let colon = value.lastIndex(of: ":"),
                      let port = Int(value[value.index(after: colon)...]) else { continue }
                let address = String(value[..<colon])
                if seen.insert("\(pid):\(port)").inserted {
                    result.append(Listener(port: port, pid: pid, command: cmd, address: address))
                }
            default: break
            }
        }
        guard !result.isEmpty else { return [] }

        let pids = Array(Set(result.map(\.pid))).map(String.init).joined(separator: ",")

        // Working directory of each process tells you which project it is.
        var cwds: [Int32: String] = [:]
        var cur: Int32 = 0
        for line in Shell.run("/usr/sbin/lsof", ["-a", "-d", "cwd", "-p", pids, "-F", "pn"]).split(separator: "\n") {
            if line.first == "p" { cur = Int32(line.dropFirst()) ?? 0 }
            if line.first == "n" { cwds[cur] = String(line.dropFirst()) }
        }

        // Uptime and full command line.
        var info: [Int32: (TimeInterval?, String)] = [:]
        for line in Shell.run("/bin/ps", ["-o", "pid=,etime=,command=", "-p", pids]).split(separator: "\n") {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count >= 3, let p = Int32(parts[0]) else { continue }
            info[p] = (parseElapsed(String(parts[1])), parts[2...].joined(separator: " "))
        }

        return result.map { l in
            var l = l
            l.cwd = cwds[l.pid] ?? ""
            l.uptime = info[l.pid]?.0
            l.fullCommand = info[l.pid]?.1 ?? l.command
            return l
        }.sorted { $0.port < $1.port }
    }

    /// ps etime format: [[dd-]hh:]mm:ss
    static func parseElapsed(_ s: String) -> TimeInterval? {
        var days = 0.0
        var rest = Substring(s)
        if let dash = rest.firstIndex(of: "-") {
            days = Double(rest[..<dash]) ?? 0
            rest = rest[rest.index(after: dash)...]
        }
        let parts = rest.split(separator: ":").compactMap { Double($0) }
        guard !parts.isEmpty else { return nil }
        return days * 86400 + parts.reduce(0) { $0 * 60 + $1 }
    }
}
