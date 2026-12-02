import Foundation

/// One connection to a Samsung Tizen TV (2016 and newer).
///
/// The TV listens on a WebSocket: `wss://<ip>:8002/api/v2/channels/samsung.remote.control`.
/// On the first connection the TV shows "Allow / Deny" on screen. When the person
/// selects Allow, the TV replies with `ms.channel.connect` and a token. We keep the
/// token, and next time the TV lets us in without asking.
/// The TV uses a self-signed certificate, so we trust it only for this host.
/// Older models without port 8002 are tried once on plain `ws://<ip>:8001`.
final class SamsungSession: NSObject, URLSessionWebSocketDelegate {
    enum Status: Equatable {
        case connecting
        /// No answer yet: the TV is most likely showing the Allow prompt.
        case waitingForApproval
        case connected
        /// The person chose Deny on the TV, or the TV blocks this phone.
        case denied
        case disconnected(String)
    }

    /// Name the TV shows in its prompt and in its device list.
    static let clientName = "TV Remote"

    var onStatus: ((Status) -> Void)?
    var onToken: ((String) -> Void)?
    var onApps: (([TVApp]) -> Void)?
    /// True while the TV has a text field open and accepts typed text.
    var onKeyboard: ((Bool) -> Void)?
    /// Text that is already in the TV's open text field (sent as base64 by the TV).
    var onKeyboardText: ((String) -> Void)?

    let host: String
    private var token: String?
    private var secure = true
    private var urlSession: URLSession!
    private var task: URLSessionWebSocketTask?
    private var isConnected = false
    private var stopped = false
    private var approvalHint: DispatchWorkItem?
    private var giveUp: DispatchWorkItem?
    private var pingTimer: Timer?

    init(host: String, token: String?) {
        self.host = host
        self.token = token
        super.init()
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }

    // MARK: Lifecycle

    func start() {
        stopped = false
        open()
    }

    func stop() {
        stopped = true
        approvalHint?.cancel()
        giveUp?.cancel()
        pingTimer?.invalidate()
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        urlSession.invalidateAndCancel()
    }

    private func open() {
        var parts = URLComponents()
        parts.scheme = secure ? "wss" : "ws"
        parts.host = host
        parts.port = secure ? 8002 : 8001
        parts.path = "/api/v2/channels/samsung.remote.control"
        var query = [URLQueryItem(name: "name", value: Data(Self.clientName.utf8).base64EncodedString())]
        if secure, let token, !token.isEmpty { query.append(URLQueryItem(name: "token", value: token)) }
        parts.queryItems = query
        guard let url = parts.url else { return finish(.disconnected("bad address")) }

        onStatus?(.connecting)
        let task = urlSession.webSocketTask(with: url)
        task.maximumMessageSize = 4 * 1024 * 1024
        self.task = task
        task.resume()
        receive(on: task)

        // A TV that already knows us answers within a second. A longer silence
        // means it is waiting for the person to press Allow.
        let hint = DispatchWorkItem { [weak self] in
            guard let self, !self.isConnected, !self.stopped else { return }
            self.onStatus?(.waitingForApproval)
        }
        approvalHint = hint
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: hint)

        // Samsung keeps the prompt on screen for about 30 seconds.
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, !self.isConnected, !self.stopped else { return }
            self.finish(.disconnected("timeout"))
        }
        giveUp = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: timeout)
    }

    private func receive(on task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            DispatchQueue.main.async {
                guard let self, !self.stopped, task === self.task else { return }
                switch result {
                case .success(.string(let text)):
                    self.handle(text)
                    self.receive(on: task)
                case .success(.data(let data)):
                    self.handle(String(decoding: data, as: UTF8.self))
                    self.receive(on: task)
                case .success:
                    self.receive(on: task)
                case .failure(let error):
                    self.connectionLost(error.localizedDescription)
                }
            }
        }
    }

    private func connectionLost(_ message: String) {
        // Older TVs have no secure port: try the plain one once before giving up.
        if !isConnected && secure {
            secure = false
            task?.cancel()
            approvalHint?.cancel()
            giveUp?.cancel()
            open()
            return
        }
        finish(.disconnected(message))
    }

    private func finish(_ status: Status) {
        guard !stopped else { return }
        stop()
        onStatus?(status)
    }

    // MARK: Incoming events

    private func handle(_ text: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let event = object["event"] as? String else { return }
        let data = object["data"]

        switch event {
        case "ms.channel.connect":
            isConnected = true
            approvalHint?.cancel()
            giveUp?.cancel()
            if let info = data as? [String: Any], let newToken = info["token"] as? String, !newToken.isEmpty {
                token = newToken
                onToken?(newToken)
            }
            onStatus?(.connected)
            startPing()
            requestInstalledApps()
        case "ms.channel.unauthorized":
            finish(.denied)
        case "ms.channel.timeOut":
            finish(.disconnected("timeout"))
        case "ms.remote.imeStart":
            onKeyboard?(true)
        case "ms.remote.imeUpdate":
            if let encoded = data as? String, let raw = Data(base64Encoded: encoded) {
                onKeyboardText?(String(decoding: raw, as: UTF8.self))
            }
        case "ms.remote.imeEnd", "ms.remote.imeDone":
            onKeyboard?(false)
        case "ed.installedApp.get":
            parseApps(data)
        default:
            break
        }
    }

    private func parseApps(_ data: Any?) {
        guard let info = data as? [String: Any], let list = info["data"] as? [[String: Any]] else { return }
        let apps: [TVApp] = list.compactMap { item in
            guard let id = item["appId"] as? String, let name = item["name"] as? String else { return nil }
            let type = (item["app_type"] as? Int) ?? Int("\(item["app_type"] ?? "")") ?? 2
            return TVApp(id: id, name: name, isNative: type == 4)
        }
        if !apps.isEmpty { onApps?(apps) }
    }

    // MARK: Commands

    enum Action: String { case click = "Click", press = "Press", release = "Release" }

    func send(_ key: SamsungKey, action: Action = .click) {
        send([
            "method": "ms.remote.control",
            "params": [
                "Cmd": action.rawValue,
                "DataOfCmd": key.rawValue,
                "Option": "false",
                "TypeOfRemote": "SendRemoteKey"
            ]
        ])
    }

    /// Types text into the TV's open text field and confirms it, like pressing
    /// Done on the TV keyboard (the TV then starts the search).
    func sendText(_ text: String) {
        send([
            "method": "ms.remote.control",
            "params": [
                "Cmd": Data(text.utf8).base64EncodedString(),
                "DataOfCmd": "base64",
                "TypeOfRemote": "SendInputString"
            ]
        ])
        send(["method": "ms.remote.control", "params": ["TypeOfRemote": "SendInputEnd"]])
    }

    func launch(_ app: TVApp) {
        emit("ed.apps.launch", data: ["appId": app.id, "action_type": app.actionType])
    }

    func requestInstalledApps() {
        emit("ed.installedApp.get", data: "")
    }

    private func emit(_ event: String, data: Any) {
        send(["method": "ms.channel.emit", "params": ["event": event, "to": "host", "data": data]])
    }

    private func send(_ message: [String: Any]) {
        guard isConnected, let task,
              let data = try? JSONSerialization.data(withJSONObject: message),
              let text = String(data: data, encoding: .utf8) else { return }
        task.send(.string(text)) { [weak self] error in
            guard let error else { return }
            DispatchQueue.main.async { self?.finish(.disconnected(error.localizedDescription)) }
        }
    }

    /// Keeps the connection alive while the app is open.
    private func startPing() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.task?.sendPing { _ in }
        }
    }

    // MARK: URLSession delegate

    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        // The TV's certificate is self-signed. Accept it only for the TV's own address.
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           challenge.protectionSpace.host == host,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        guard webSocketTask === task else { return }
        connectionLost("closed")
    }
}
