import Foundation
import Network

/// Sends 6-DOF pose packets as JSON via UDP to the BeamNG BeamHeld.cam mod (default port 47821)
/// and listens for periodic `{"pcAck":1,"enabled":...}` responses from BeamNG.
final class UDPSender: ObservableObject {

    static let defaultPort: UInt16 = 47821

    // MARK: - Published state
    @Published var isConnected: Bool = false
    @Published var isModAcked: Bool = false
    @Published var isModEnabled: Bool = true
    @Published var isTesting: Bool = false
    @Published var statusMessage: String = "Disconnected"
    @Published var packetsPerSecond: Int = 0

    // MARK: - Wire models
    private struct OutgoingPacket: Encodable {
        struct SensorData: Encodable {
            struct Quaternion: Encodable { let x, y, z, w: Float }
            struct Position: Encodable { let x, y, z: Float }
            let quaternion: Quaternion
            let position: Position
            let trackingState: String
        }
        let sensordata: SensorData
        let hold: Bool
        let recenter: Bool?
    }

    private struct AckPacket: Decodable {
        let pcAck: Int?
        let enabled: Bool?
    }

    // MARK: - Private
    private var connection: NWConnection?
    private let networkQueue = DispatchQueue(label: "com.beamheld.udp", qos: .userInteractive)
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private var ppsCounter: Int = 0
    private var ppsTimer: Timer?
    private var lastAckDate: Date?
    private var pendingRecenter: Bool = false

    // MARK: - Connect
    func connect(to ipAddress: String, port: UInt16 = UDPSender.defaultPort) {
        disconnect()

        let trimmedIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIP.isEmpty else {
            DispatchQueue.main.async {
                self.statusMessage = "⚠️ Enter PC IP"
            }
            return
        }

        let host = NWEndpoint.Host(trimmedIP)
        let nwPort = NWEndpoint.Port(rawValue: port) ?? NWEndpoint.Port(rawValue: UDPSender.defaultPort)!

        let conn = NWConnection(host: host, port: nwPort, using: .udp)
        connection = conn

        conn.stateUpdateHandler = { [weak self] state in
            self?.handleState(state, on: conn)
        }
        conn.start(queue: networkQueue)

        ppsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.networkQueue.async {
                let count = self.ppsCounter
                self.ppsCounter = 0
                let timedOut = self.lastAckDate.map { Date().timeIntervalSince($0) > 2.5 } ?? false

                DispatchQueue.main.async {
                    self.packetsPerSecond = count
                    if timedOut && self.isModAcked {
                        self.isModAcked = false
                        if self.isConnected {
                            self.statusMessage = "⏳ Waiting BeamNG"
                        }
                    }
                }
            }
        }
    }

    // MARK: - Disconnect
    func disconnect() {
        let oldConn = connection
        connection = nil
        oldConn?.cancel()

        ppsTimer?.invalidate()
        ppsTimer = nil

        networkQueue.async {
            self.ppsCounter = 0
            self.lastAckDate = nil
            self.pendingRecenter = false
        }

        DispatchQueue.main.async {
            self.isConnected = false
            self.isModAcked = false
            self.isModEnabled = true
            self.isTesting = false
            self.statusMessage = "Disconnected"
            self.packetsPerSecond = 0
        }
    }

    // MARK: - Send Pose
    /// Sends a JSON pose packet compatible with `phoneCam.lua`.
    func sendPose(x: Float, y: Float, z: Float,
                  qx: Float, qy: Float, qz: Float, qw: Float,
                  trackingState: String,
                  hold: Bool) {
        guard !isTesting else { return }
        sendRawPacket(x: x, y: y, z: z,
                      qx: qx, qy: qy, qz: qz, qw: qw,
                      trackingState: trackingState,
                      hold: hold)
    }

    /// Requests a camera recenter on the next outgoing packet.
    func requestRecenter() {
        networkQueue.async {
            self.pendingRecenter = true
        }
    }

    // MARK: - Test (360° spin)
    /// Sends a sequence of rotation packets simulating a 360° spin.
    func sendTestSequence() {
        guard isConnected else { return }
        DispatchQueue.main.async { self.isTesting = true }

        let steps = 60
        let interval = 0.025
        for i in 0...steps {
            let angle = Float(i) / Float(steps) * Float.pi * 2
            let halfAngle = angle / 2
            let qx: Float = 0
            let qy: Float = sin(halfAngle)
            let qz: Float = 0
            let qw: Float = cos(halfAngle)

            networkQueue.asyncAfter(deadline: .now() + Double(i) * interval) { [weak self] in
                guard let self = self, self.isConnected else { return }
                self.sendRawPacket(x: 0, y: 0, z: 0,
                                   qx: qx, qy: qy, qz: qz, qw: qw,
                                   trackingState: "GYRO",
                                   hold: false)
                if i == steps {
                    DispatchQueue.main.async {
                        self.isTesting = false
                    }
                }
            }
        }
    }

    // MARK: - Private helpers
    private func sendRawPacket(x: Float, y: Float, z: Float,
                               qx: Float, qy: Float, qz: Float, qw: Float,
                               trackingState: String,
                               hold: Bool) {
        guard [x, y, z, qx, qy, qz, qw].allSatisfy({ $0.isFinite }) else { return }

        networkQueue.async { [weak self] in
            guard let self = self, let conn = self.connection, conn.state == .ready else { return }

            let recenterFlag: Bool? = self.pendingRecenter ? true : nil
            self.pendingRecenter = false

            let packet = OutgoingPacket(
                sensordata: .init(
                    quaternion: .init(x: qx, y: qy, z: qz, w: qw),
                    position: .init(x: x, y: y, z: z),
                    trackingState: trackingState
                ),
                hold: hold,
                recenter: recenterFlag
            )

            guard let data = try? self.encoder.encode(packet) else { return }

            conn.send(content: data, completion: .contentProcessed { [weak self] error in
                if error == nil {
                    self?.ppsCounter += 1
                }
            })
        }
    }

    private func handleState(_ state: NWConnection.State, on conn: NWConnection) {
        switch state {
        case .ready:
            DispatchQueue.main.async {
                self.isConnected = true
                if !self.isModAcked {
                    self.statusMessage = "⏳ Waiting BeamNG"
                }
            }
            receiveLoop(on: conn)
        case .failed(let error):
            DispatchQueue.main.async {
                self.isConnected = false
                self.isModAcked = false
                self.statusMessage = "❌ Failed: \(error.localizedDescription)"
            }
        case .cancelled:
            DispatchQueue.main.async {
                self.isConnected = false
                self.isModAcked = false
                self.statusMessage = "Disconnected"
            }
        case .waiting(let error):
            DispatchQueue.main.async {
                self.isConnected = false
                self.isModAcked = false
                self.statusMessage = "⏳ Waiting: \(error.localizedDescription)"
            }
        default:
            break
        }
    }

    private func receiveLoop(on conn: NWConnection) {
        conn.receiveMessage { [weak self] content, _, _, error in
            guard let self = self, self.connection === conn else { return }

            if let data = content, !data.isEmpty,
               let ack = try? self.decoder.decode(AckPacket.self, from: data),
               ack.pcAck == 1 {
                self.lastAckDate = Date()
                let enabled = ack.enabled ?? true
                DispatchQueue.main.async {
                    self.isModAcked = true
                    self.isModEnabled = enabled
                    self.statusMessage = enabled ? "✅ Mod Connected" : "⚠️ Mod Disabled"
                }
            }

            if error == nil && conn.state == .ready {
                self.receiveLoop(on: conn)
            }
        }
    }
}
