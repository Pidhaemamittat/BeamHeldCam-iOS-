import Foundation
import Network

/// Sends 6-DOF pose packets via UDP to the BeamNG BeamHeld.cam mod.
/// Packet layout (28 bytes, little-endian floats): x, y, z, qx, qy, qz, qw
final class UDPSender: ObservableObject {

    // MARK: - Published state
    @Published var isConnected: Bool = false
    @Published var statusMessage: String = "Disconnected"
    @Published var packetsPerSecond: Int = 0

    // MARK: - Private
    private var connection: NWConnection?
    private var host: NWEndpoint.Host = ""
    private var port: NWEndpoint.Port = 5555

    private var ppsCounter: Int = 0
    private var ppsTimer: Timer?

    // MARK: - Connect
    func connect(to ipAddress: String, port: UInt16 = 5555) {
        disconnect()

        guard !ipAddress.isEmpty else {
            statusMessage = "⚠️ Enter a valid IP address"
            return
        }

        host = NWEndpoint.Host(ipAddress)
        self.port = NWEndpoint.Port(rawValue: port) ?? 5555

        let conn = NWConnection(host: host, port: self.port, using: .udp)
        connection = conn

        conn.stateUpdateHandler = { [weak self] state in
            DispatchQueue.main.async {
                self?.handleState(state)
            }
        }
        conn.start(queue: .global(qos: .userInteractive))

        // Start PPS counter timer
        ppsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                self.packetsPerSecond = self.ppsCounter
                self.ppsCounter = 0
            }
        }
    }

    // MARK: - Disconnect
    func disconnect() {
        connection?.cancel()
        connection = nil
        ppsTimer?.invalidate()
        ppsTimer = nil
        ppsCounter = 0
        DispatchQueue.main.async {
            self.isConnected = false
            self.statusMessage = "Disconnected"
            self.packetsPerSecond = 0
        }
    }

    // MARK: - Send Pose
    /// Call this for every ARFrame (up to 60 Hz).
    func sendPose(x: Float, y: Float, z: Float,
                  qx: Float, qy: Float, qz: Float, qw: Float) {
        guard isConnected, let conn = connection else { return }

        var floats: [Float] = [x, y, z, qx, qy, qz, qw]
        let data = floats.withUnsafeMutableBytes { Data($0) }

        conn.send(content: data, completion: .contentProcessed { [weak self] error in
            if error == nil {
                self?.ppsCounter += 1
            }
        })
    }

    // MARK: - Test (360° roll)
    /// Sends a sequence of rotation packets simulating a 360° Y-axis spin.
    func sendTestSequence() {
        guard isConnected else { return }
        let steps = 60
        for i in 0...steps {
            let angle = Float(i) / Float(steps) * Float.pi * 2
            let halfAngle = angle / 2
            // Quaternion for rotation around Y axis
            let qx: Float = 0
            let qy: Float = sin(halfAngle)
            let qz: Float = 0
            let qw: Float = cos(halfAngle)
            DispatchQueue.global().asyncAfter(deadline: .now() + Double(i) * 0.025) {
                self.sendPose(x: 0, y: 0, z: 0, qx: qx, qy: qy, qz: qz, qw: qw)
            }
        }
    }

    // MARK: - Private state handler
    private func handleState(_ state: NWConnection.State) {
        switch state {
        case .ready:
            isConnected = true
            statusMessage = "✅ Connected"
        case .failed(let error):
            isConnected = false
            statusMessage = "❌ Failed: \(error.localizedDescription)"
        case .cancelled:
            isConnected = false
            statusMessage = "Disconnected"
        case .waiting(let error):
            isConnected = false
            statusMessage = "⏳ Waiting: \(error.localizedDescription)"
        default:
            break
        }
    }
}
