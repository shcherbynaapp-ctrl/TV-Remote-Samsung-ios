import Foundation
import Darwin

/// A Samsung TV found on the local network.
struct FoundTV: Identifiable, Hashable {
    var id: String { host }
    let host: String
    let name: String
    let model: String
}

/// Finds Samsung TVs on the home Wi-Fi.
///
/// Every Tizen TV answers `GET http://<ip>:8001/api/v2/` with a short JSON
/// description. We ask each address of the phone's own /24 network in small
/// batches. This needs only the Local Network permission, no multicast
/// entitlement. The first request is also what makes iOS show that permission prompt.
@MainActor
final class TVDiscovery: ObservableObject {
    @Published private(set) var found: [FoundTV] = []
    @Published private(set) var isScanning = false
    /// False when the phone is not on Wi-Fi.
    @Published private(set) var hasWiFi = true

    private var scan: Task<Void, Never>?
    private var retried = false

    /// One session for the whole scan instead of one per address.
    nonisolated private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 1.5
        config.timeoutIntervalForResource = 2
        config.httpMaximumConnectionsPerHost = 1
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    func start() {
        scan?.cancel()
        guard let local = Self.wifiAddress() else {
            hasWiFi = false
            isScanning = false
            return
        }
        hasWiFi = true
        isScanning = true
        let prefix = local.split(separator: ".").prefix(3).joined(separator: ".")
        let hosts = (1...254).map { "\(prefix).\($0)" }.filter { $0 != local }

        scan = Task { [weak self] in
            for batch in stride(from: 0, to: hosts.count, by: 32) {
                if Task.isCancelled { return }
                let slice = Array(hosts[batch..<min(batch + 32, hosts.count)])
                await withTaskGroup(of: FoundTV?.self) { group in
                    for host in slice { group.addTask { await Self.probe(host) } }
                    // This task runs on the main actor, so results can be added directly.
                    for await tv in group {
                        if let tv { self?.add(tv) }
                    }
                }
            }
            guard let self, !Task.isCancelled else { return }
            // The very first scan runs while iOS still shows the Local Network
            // question, so every request fails. Scan once more after it.
            if self.found.isEmpty && !self.retried {
                self.retried = true
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if !Task.isCancelled { self.start() }
                return
            }
            self.isScanning = false
        }
    }

    func stop() {
        scan?.cancel()
        isScanning = false
    }

    private func add(_ tv: FoundTV) {
        guard !found.contains(where: { $0.host == tv.host }) else { return }
        Haptics.tick()
        found.append(tv)
        found.sort { $0.name < $1.name }
    }

    /// Asks one address whether it is a Samsung TV.
    nonisolated static func probe(_ host: String, timeout: TimeInterval = 1.5) async -> FoundTV? {
        guard let url = URL(string: "http://\(host):8001/api/v2/") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let device = json["device"] as? [String: Any] ?? [:]
        let type = (device["type"] as? String ?? json["type"] as? String ?? "").lowercased()
        let name = Self.cleanName(device["name"] as? String ?? json["name"] as? String ?? "")
        let model = device["modelName"] as? String ?? ""
        guard type.contains("samsung") || type.contains("tv") || !model.isEmpty else { return nil }
        return FoundTV(host: host, name: name.isEmpty ? "Smart TV" : name, model: model)
    }

    /// The TV reports names like "[TV] Samsung 7 Series (55)"; drop the "[TV]" prefix.
    nonisolated static func cleanName(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespaces)
        if name.hasPrefix("[TV]") { name = String(name.dropFirst(4)).trimmingCharacters(in: .whitespaces) }
        return name.replacingOccurrences(of: "&#x27;", with: "'")
    }

    /// The phone's IPv4 address on Wi-Fi (interface en0), or nil.
    nonisolated static func wifiAddress() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = pointer {
            defer { pointer = entry.pointee.ifa_next }
            guard let addr = entry.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
                  String(cString: entry.pointee.ifa_name) == "en0" else { continue }
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &buffer, socklen_t(buffer.count),
                           nil, 0, NI_NUMERICHOST) == 0 {
                return String(cString: buffer)
            }
        }
        return nil
    }

    /// True for a plain IPv4 address such as 192.168.1.20.
    nonisolated static func isValidAddress(_ text: String) -> Bool {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 4 && parts.allSatisfy { part in
            guard let n = Int(part), String(n) == part else { return false }
            return (0...255).contains(n)
        }
    }
}
