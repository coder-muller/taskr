import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings() }
            Tab("Tasks", systemImage: "checklist") { TaskSettings() }
            Tab("About", systemImage: "info.circle") { AboutSettings() }
        }
        .scenePadding()
        .frame(width: 500)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(Zoom.key) private var zoom = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsSection("Appearance") {
                HStack(spacing: 14) {
                    ForEach(Appearance.allCases) { mode in
                        AppearanceCard(mode: mode, selected: appearance == mode) {
                            appearance = mode
                            // Apply here too: the main window may be closed.
                            mode.apply()
                        }
                    }
                }
            }

            SettingsSection("Text size", detail: "Also ⌘+ and ⌘− in the main window.") {
                HStack(spacing: 12) {
                    Text("A").font(.system(size: 11))
                    Slider(value: zoomIndex, in: 0...Double(Zoom.steps.count - 1), step: 1)
                    Text("A").font(.system(size: 17))
                    Text("\(Int((zoom * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
    }

    private var zoomIndex: Binding<Double> {
        Binding {
            Double(Zoom.steps.firstIndex { abs($0 - zoom) < 0.001 } ?? 2)
        } set: { index in
            zoom = Zoom.steps[Int(index.rounded())]
        }
    }
}

// MARK: - Tasks

private struct TaskSettings: View {
    @AppStorage(CleanupInterval.key) private var cleanup = CleanupInterval.never

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsSection("Delete completed tasks",
                            detail: cleanup == .never
                                ? "Completed tasks stay until you delete them."
                                : "Tasks and their attachments are deleted once they’ve been done for longer than this.") {
                Picker("Delete completed tasks", selection: $cleanup) {
                    ForEach(CleanupInterval.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }

            SettingsSection("Attachments", detail: "Images and videos are copied into Taskr, so they stay even if you move the original.") {
                Button("Show Attachments in Finder") {
                    Persistence.prepareDirectories()
                    NSWorkspace.shared.open(Persistence.attachmentsURL)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
    }
}

// MARK: - About

private struct AboutSettings: View {
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"

    var body: some View {
        VStack(spacing: 10) {
            GraphiteMark(size: 72)
                .padding(.bottom, 4)
            Text("Taskr").font(.system(size: 17, weight: .semibold))
            Text("Version \(version)").foregroundStyle(.secondary).font(.system(size: 12))
            Text("Everything stays on this Mac. No account, no sync, no tracking.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
            Link("View on GitHub", destination: URL(string: "https://github.com/coder-muller/taskr")!)
                .font(.system(size: 12))
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}

// MARK: - Building blocks

private struct SettingsSection<Content: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder var content: Content

    init(_ title: String, detail: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.detail = detail
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold))
            content
            if let detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
        }
    }
}
