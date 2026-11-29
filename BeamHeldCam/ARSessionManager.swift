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
    var gyroOnly: Bool = false   // If true, sends only rotation (position stays 0)
    var holdCamera: Bool = false // If true, pose updates are suppressed

    // MARK: - Start
    func startSession() {
        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = .gravity   // Y = up (matches BeamNG convention)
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
        guard !holdCamera else { return }
        let transform = frame.camera.transform

        // Position (column 3)
        let px: Float = gyroOnly ? 0 : transform.columns.3.x * (invertX ? -1 : 1)
        let py: Float = gyroOnly ? 0 : transform.columns.3.y * (invertY ? -1 : 1)
        let pz: Float = gyroOnly ? 0 : transform.columns.3.z * (invertZ ? -1 : 1)

        // Orientation → quaternion
        let rotation = simd_quatf(transform)
        let qx = rotation.vector.x * (invertX ? -1 : 1)
        let qy = rotation.vector.y * (invertY ? -1 : 1)
        let qz = rotation.vector.z * (invertZ ? -1 : 1)
        let qw = rotation.vector.w

        let pose = PoseData(x: px, y: py, z: pz, qx: qx, qy: qy, qz: qz, qw: qw)
        onPose?(pose)

        // Update tracking state label on main thread
        let stateText = trackingStateText(for: frame.camera.trackingState)
        DispatchQueue.main.async { [weak self] in
            self?.trackingState = stateText
            self?.isTracking = (frame.camera.trackingState == .normal)
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.trackingState = "❌ AR Error: \(error.localizedDescription)"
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
        case .normal:                        return "✅ Tracking"
        case .notAvailable:                  return "⚠️ Not available"
        case .limited(.initializing):        return "🔄 Initializing…"
        case .limited(.excessiveMotion):     return "⚡ Too fast"
        case .limited(.insufficientFeatures):return "🌑 Poor lighting"
        case .limited(.relocalizing):        return "🔍 Relocalizing…"
        @unknown default:                    return "Unknown"
        }
    }
}

// MARK: - Pose model
struct PoseData {
    var x, y, z: Float        // position
    var qx, qy, qz, qw: Float // quaternion orientation
}
