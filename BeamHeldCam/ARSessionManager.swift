import Foundation
import ARKit
import simd

/// Manages the ARKit session and extracts 6-DOF pose data for every frame.
final class ARSessionManager: NSObject, ObservableObject, ARSessionDelegate {

    // MARK: - Published
    @Published var trackingState: String = "Not started"
    @Published var isTracking: Bool = false

    // MARK: - Internal
    let session = ARSession()

    /// Called for each ARFrame; subscribe to receive pose.
    var onPose: ((PoseData) -> Void)?

    // MARK: - Axis inversion settings (adjustable via UI)
    var invertX: Bool = false
    var invertY: Bool = false
    var invertZ: Bool = false
    var gyroOnly: Bool = false   // If true, sends "GYRO" state (position stays 0)

    private var lastStateText: String = ""
    private var lastIsTracking: Bool = false

    // MARK: - Start
    func startSession() {
        guard ARWorldTrackingConfiguration.isSupported else {
            DispatchQueue.main.async {
                self.trackingState = "⚠️ ARKit unsupported"
                self.isTracking = false
            }
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = .gravity   // Y = up
        config.isAutoFocusEnabled = true
        session.delegate = self
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
    }

    // MARK: - Stop
    func stopSession() {
        session.pause()
        DispatchQueue.main.async {
            self.isTracking = false
            self.trackingState = "Paused"
        }
    }

    // MARK: - ARSessionDelegate
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let transform = frame.camera.transform
        let normalTracking = (frame.camera.trackingState == .normal)
        let useGyroOnly = gyroOnly || !normalTracking

        // Position (column 3)
        let px: Float = useGyroOnly ? 0 : transform.columns.3.x * (invertX ? -1 : 1)
        let py: Float = useGyroOnly ? 0 : transform.columns.3.y * (invertY ? -1 : 1)
        let pz: Float = useGyroOnly ? 0 : transform.columns.3.z * (invertZ ? -1 : 1)

        // Orientation → quaternion
        let rotation = simd_quatf(transform)
        let qx = rotation.vector.x * (invertX ? -1 : 1)
        let qy = rotation.vector.y * (invertY ? -1 : 1)
        let qz = rotation.vector.z * (invertZ ? -1 : 1)
        let qw = rotation.vector.w

        let stateLabel = useGyroOnly ? "GYRO" : "TRACKING"
        let pose = PoseData(x: px, y: py, z: pz,
                            qx: qx, qy: qy, qz: qz, qw: qw,
                            modTrackingState: stateLabel)
        onPose?(pose)

        // Update tracking state label on main thread only when changed
        let stateText = trackingStateText(for: frame.camera.trackingState)
        if stateText != lastStateText || normalTracking != lastIsTracking {
            lastStateText = stateText
            lastIsTracking = normalTracking
            DispatchQueue.main.async { [weak self] in
                self?.trackingState = stateText
                self?.isTracking = normalTracking
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.trackingState = "❌ AR Error"
            self?.isTracking = false
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async { [weak self] in
            self?.trackingState = "⏸ Interrupted"
            self?.isTracking = false
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        startSession()
    }

    // MARK: - Helpers
    private func trackingStateText(for state: ARCamera.TrackingState) -> String {
        switch state {
        case .normal:                         return "✅ Tracking"
        case .notAvailable:                   return "⚠️ Not available"
        case .limited(.initializing):         return "🔄 Initializing…"
        case .limited(.excessiveMotion):      return "⚡ Too fast"
        case .limited(.insufficientFeatures): return "🌑 Poor lighting"
        case .limited(.relocalizing):         return "🔍 Relocalizing…"
        @unknown default:                     return "Unknown"
        }
    }
}

// MARK: - Pose model
struct PoseData {
    var x, y, z: Float             // position
    var qx, qy, qz, qw: Float      // quaternion orientation
    var modTrackingState: String   // "TRACKING" or "GYRO"
}
