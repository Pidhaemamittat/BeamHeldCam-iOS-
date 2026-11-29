import SwiftUI

/// Main view: connection panel + live status + advanced HUD.
struct ContentView: View {

    // MARK: - Settings (persisted)
    @AppStorage("serverIP")   private var serverIP: String = ""
    @AppStorage("serverPort") private var serverPort: String = "5555"
    @AppStorage("invertX")    private var invertX: Bool = false
    @AppStorage("invertY")    private var invertY: Bool = false
    @AppStorage("invertZ")    private var invertZ: Bool = false
    @AppStorage("gyroOnly")   private var gyroOnly: Bool = false
    @AppStorage("holdCamera") private var holdCamera: Bool = false

    // MARK: - Managers
    @StateObject private var udp = UDPSender()
    @StateObject private var ar  = ARSessionManager()

    @State private var showAdvanced = false
    @State private var testFlash    = false

    var body: some View {
        NavigationView {
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [Color(hex: "0d0d1a"), Color(hex: "1a1a2e")],
                    startPoint: .top, endPoint: .bottom
                ).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {

                        // ── Logo / Title ──────────────────────────────
                        headerView

                        // ── Status pills ──────────────────────────────
                        statusRow

                        // ── Connection panel ─────────────────────────
                        connectionPanel

                        // ── Control buttons ───────────────────────────
                        controlButtons

                        // ── Advanced HUD ──────────────────────────────
                        if showAdvanced {
                            advancedHUD
                        }

                        // ── Pose live readout ─────────────────────────
                        if udp.isConnected {
                            liveReadout
                        }

                        Spacer(minLength: 40)
                    }
                    .padding()
                }
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .onAppear { ar.startSession() }
        .onChange(of: invertX) { ar.invertX = $0 }
        .onChange(of: invertY) { ar.invertY = $0 }
        .onChange(of: invertZ) { ar.invertZ = $0 }
        .onChange(of: gyroOnly) { ar.gyroOnly = $0 }
        .onDisappear { ar.stopSession(); udp.disconnect() }
        // Wire AR → UDP
        .onAppear {
            ar.onPose = { [weak ar] pose in
                guard let ar = ar, !ar.holdCamera else { return }
                self.udp.sendPose(
                    x: pose.x, y: pose.y, z: pose.z,
                    qx: pose.qx, qy: pose.qy, qz: pose.qz, qw: pose.qw
                )
            }
            ar.holdCamera = holdCamera
        }
        .onChange(of: holdCamera) { ar.holdCamera = $0 }
    }

    // MARK: - Header
    var headerView: some View {
        VStack(spacing: 4) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(Color(hex: "00d4ff"))
            Text("BeamHeld.cam")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("iOS · ARKit 6-DOF Camera")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .padding(.top, 20)
    }

    // MARK: - Status row
    var statusRow: some View {
        HStack(spacing: 12) {
            StatusPill(label: "Network",
                       value: udp.statusMessage,
                       active: udp.isConnected)
            StatusPill(label: "ARKit",
                       value: ar.trackingState,
                       active: ar.isTracking)
            StatusPill(label: "PPS",
                       value: "\(udp.packetsPerSecond)",
                       active: udp.packetsPerSecond > 0)
        }
    }

    // MARK: - Connection panel
    var connectionPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Connection", systemImage: "network")
                .font(.headline)
                .foregroundColor(.white)

            HStack {
                TextField("PC IP Address (e.g. 192.168.1.42)", text: $serverIP)
                    .keyboardType(.decimalPad)
                    .textContentType(.URL)
                    .padding(10)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
                    .foregroundColor(.white)
                    .tint(.white)

                TextField("Port", text: $serverPort)
                    .keyboardType(.numberPad)
                    .padding(10)
                    .frame(width: 70)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
                    .foregroundColor(.white)
                    .tint(.white)
            }

            HStack(spacing: 12) {
                Button(action: connectOrDisconnect) {
                    Label(udp.isConnected ? "Disconnect" : "Connect",
                          systemImage: udp.isConnected ? "wifi.slash" : "wifi")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BeamButtonStyle(color: udp.isConnected ? .red : Color(hex: "00d4ff")))

                Button(action: runTest) {
                    Label("Test 360°", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BeamButtonStyle(color: Color(hex: "f97316")))
                .disabled(!udp.isConnected)
                .opacity(udp.isConnected ? 1 : 0.4)
                .scaleEffect(testFlash ? 1.05 : 1.0)
                .animation(.spring(response: 0.2), value: testFlash)
            }
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(16)
    }

    // MARK: - Control buttons
    var controlButtons: some View {
        HStack(spacing: 12) {
            // Hold toggle
            Button {
                holdCamera.toggle()
            } label: {
                Label(holdCamera ? "HELD (frozen)" : "Hold",
                      systemImage: holdCamera ? "lock.fill" : "lock.open")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(BeamButtonStyle(color: holdCamera ? Color(hex: "facc15") : Color.white.opacity(0.2)))

            // Advanced toggle
            Button {
                withAnimation { showAdvanced.toggle() }
            } label: {
                Label("Advanced HUD", systemImage: "slider.horizontal.3")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(BeamButtonStyle(color: Color.white.opacity(0.15)))
        }
    }

    // MARK: - Advanced HUD
    var advancedHUD: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Advanced HUD", systemImage: "gearshape.2")
                .font(.headline)
                .foregroundColor(.white)

            Toggle("Gyro-Only (no position tracking)", isOn: $gyroOnly)
            Toggle("Invert X axis", isOn: $invertX)
            Toggle("Invert Y axis", isOn: $invertY)
            Toggle("Invert Z axis", isOn: $invertZ)

            Divider().background(Color.white.opacity(0.2))

            VStack(alignment: .leading, spacing: 4) {
                Text("Troubleshooting Tips")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                Text("• Camera rotates wrong → toggle Invert axes until it matches.")
                    .font(.caption).foregroundColor(.gray)
                Text("• No motion → check Wi-Fi, same subnet, port 5555 open in firewall.")
                    .font(.caption).foregroundColor(.gray)
                Text("• Jitter → enable Gyro-Only for smoother rotation.")
                    .font(.caption).foregroundColor(.gray)
                Text("• ARKit lost → keep camera moving gently to re-initialize.")
                    .font(.caption).foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(16)
        .toggleStyle(SwitchToggleStyle(tint: Color(hex: "00d4ff")))
        .foregroundColor(.white)
    }

    // MARK: - Live readout
    @State private var livePose: PoseData = PoseData(x:0,y:0,z:0,qx:0,qy:0,qz:1,qw:0)

    var liveReadout: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Live Pose", systemImage: "waveform.path.ecg")
                .font(.headline).foregroundColor(.white)
            Text(String(format: "Pos  X: %+.3f  Y: %+.3f  Z: %+.3f",
                        livePose.x, livePose.y, livePose.z))
                .font(.system(.caption, design: .monospaced)).foregroundColor(.green)
            Text(String(format: "Quat %+.3f %+.3f %+.3f %+.3f",
                        livePose.qx, livePose.qy, livePose.qz, livePose.qw))
                .font(.system(.caption, design: .monospaced)).foregroundColor(Color(hex: "00d4ff"))
        }
        .padding()
        .background(Color.black.opacity(0.3))
        .cornerRadius(12)
        .onAppear {
            ar.onPose = { pose in
                DispatchQueue.main.async { self.livePose = pose }
                if !self.holdCamera {
                    self.udp.sendPose(x: pose.x, y: pose.y, z: pose.z,
                                      qx: pose.qx, qy: pose.qy, qz: pose.qz, qw: pose.qw)
                }
            }
        }
    }

    // MARK: - Actions
    private func connectOrDisconnect() {
        if udp.isConnected {
            udp.disconnect()
        } else {
            let p = UInt16(serverPort) ?? 5555
            udp.connect(to: serverIP, port: p)
        }
    }

    private func runTest() {
        testFlash = true
        udp.sendTestSequence()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { testFlash = false }
    }
}

// MARK: - Status Pill
struct StatusPill: View {
    let label: String
    let value: String
    let active: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.gray)
            Text(value)
                .font(.caption.bold())
                .foregroundColor(active ? Color(hex: "00d4ff") : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(active ? Color(hex: "00d4ff").opacity(0.12) : Color.white.opacity(0.07))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(active ? Color(hex: "00d4ff").opacity(0.5) : Color.clear, lineWidth: 1)
        )
    }
}

// MARK: - Button Style
struct BeamButtonStyle: ButtonStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .foregroundColor(.white)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(color.opacity(configuration.isPressed ? 0.6 : 1))
            .cornerRadius(12)
    }
}

// MARK: - Color hex helper
extension Color {
    init(hex: String) {
        let scanner = Scanner(string: hex)
        var rgb: UInt64 = 0
        scanner.scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8)  & 0xFF) / 255
        let b = Double( rgb        & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

#Preview {
    ContentView()
}
