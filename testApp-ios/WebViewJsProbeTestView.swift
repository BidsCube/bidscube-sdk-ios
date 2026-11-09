import SwiftUI

struct WebViewJsProbeTestView: View {
    @State private var selectedCreativeIndex = 0
    @State private var selectedModeIndex = 0
    @State private var logText = ""
    @State private var probeEngine = WebViewJsProbeEngine()
    @State private var previewHostView: UIView?
    @State private var autoMatrixStarted = false
    @State private var autoSdkReportStarted = false
    @State private var sdkProbeRunner = SdkLocationProbeRunner()

    private let creatives = WebViewJsProbeFixtures.all
    private let modes = WebViewJsProbeEngine.LoadMode.allCases

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Measure window.location.href, hostname, and document.referrer in banner WKWebView (parity with Android QA).")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Group {
                        Text("Creative")
                            .font(.subheadline.weight(.semibold))
                        Picker("Creative", selection: $selectedCreativeIndex) {
                            ForEach(Array(creatives.enumerated()), id: \.offset) { index, creative in
                                Text(creative.title).tag(index)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Group {
                        Text("Load mode")
                            .font(.subheadline.weight(.semibold))
                        Picker("Load mode", selection: $selectedModeIndex) {
                            ForEach(Array(modes.enumerated()), id: \.offset) { index, mode in
                                Text(mode.label).tag(index)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Button(action: runSelected) {
                        Text("Run selected")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(10)
                    }

                    Button(action: { runMatrix(creatives: [selectedCreative]) }) {
                        Text("Run matrix (selected creative × all modes)")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color.blue.opacity(0.12))
                            .cornerRadius(10)
                    }

                    Button(action: { runMatrix(creatives: creatives) }) {
                        Text("Run matrix (both creatives × all modes)")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color.blue.opacity(0.12))
                            .cornerRadius(10)
                    }

                    Button(action: runSdkPathReport) {
                        Text("Run SDK path report (Banner + Video + Native)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color.green)
                            .cornerRadius(10)
                    }

                    Text("Preview")
                        .font(.subheadline.weight(.semibold))

                    WebViewProbeHostView(hostView: $previewHostView)
                        .frame(height: 220)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    HStack {
                        Button(action: { logText = "" }) {
                            Text("Clear log")
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.gray.opacity(0.15))
                                .cornerRadius(8)
                        }

                        Button(action: {
                            probeEngine.cancelMatrix()
                            appendLog("Matrix cancelled.")
                        }) {
                            Text("Stop matrix")
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.gray.opacity(0.15))
                                .cornerRadius(8)
                        }
                    }

                    Text(logText.isEmpty ? "Ready. Run a probe to populate logs." : logText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .id("logBottom")
                }
                .padding()
            }
            .onChange(of: logText) { _ in
                withAnimation {
                    proxy.scrollTo("logBottom", anchor: .bottom)
                }
            }
        }
        .navigationTitle("WebView JS Probe")
        .onAppear {
            probeEngine.onLog = { line in
                appendLog(line)
            }
            if logText.isEmpty {
                appendLog("Ready. Key checks: location.href, document.referrer, hostname (DSP check pixel).")
            }
            sdkProbeRunner.onLog = { line in
                appendLog(line)
            }
            if ProcessInfo.processInfo.arguments.contains("-WebViewProbeAutoMatrix"), !autoMatrixStarted {
                autoMatrixStarted = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    runMatrix(creatives: creatives)
                }
            }
            if ProcessInfo.processInfo.arguments.contains("-SdkLocationProbeReport"), !autoSdkReportStarted {
                autoSdkReportStarted = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    runSdkPathReport()
                }
            }
        }
        .onDisappear {
            probeEngine.clearBanner()
            sdkProbeRunner.cancel()
        }
    }

    private var selectedCreative: WebViewJsProbeFixtures.Case {
        creatives[min(max(selectedCreativeIndex, 0), creatives.count - 1)]
    }

    private var selectedMode: WebViewJsProbeEngine.LoadMode {
        modes[min(max(selectedModeIndex, 0), modes.count - 1)]
    }

    private func runSelected() {
        guard let hostView = previewHostView else {
            appendLog("ERROR: preview host not ready")
            return
        }
        probeEngine.runProbe(
            creative: selectedCreative,
            mode: selectedMode,
            hostView: hostView
        )
    }

    private func runMatrix(creatives: [WebViewJsProbeFixtures.Case]) {
        guard let hostView = previewHostView else {
            appendLog("ERROR: preview host not ready")
            return
        }
        probeEngine.runMatrix(creatives: creatives, hostView: hostView)
    }

    private func runSdkPathReport() {
        guard let hostView = previewHostView else {
            appendLog("ERROR: preview host not ready")
            return
        }
        probeEngine.cancelMatrix()
        sdkProbeRunner.runSdkPathReport(hostView: hostView) { report in
            appendLog("—— REPORT ——")
            appendLog(report)
        }
    }

    private func appendLog(_ line: String) {
        if logText.isEmpty {
            logText = line
        } else {
            logText += "\n" + line
        }
    }
}

private struct WebViewProbeHostView: UIViewRepresentable {
    @Binding var hostView: UIView?

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = UIColor.secondarySystemBackground
        DispatchQueue.main.async {
            hostView = view
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        hostView = uiView
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        _ = coordinator
    }
}
