import SwiftUI

struct MiniWindow<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .padding(16)
            .frame(width: 360, alignment: .topLeading)
            .background(Theme.panel(scheme), in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.primary.opacity(0.08)))
            .shadow(color: .black.opacity(0.08), radius: 24, y: 12)
    }
}

struct AppMark: View {
    @State private var checked = false

    var body: some View {
        // The check draws itself in once, like the icon coming to life.
        GraphiteMark(size: 136, progress: checked ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.easeOut(duration: 0.55)) { checked = true }
            }
    }
}

struct ListsIllustration: View {
    private let names = ["Personal", "Work", "Groceries"]
    private let counts = [3, 5, 2]

    var body: some View {
        MiniWindow {
            VStack(alignment: .leading, spacing: 4) {
                Text("Lists")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.bottom, 4)
                PhaseAnimator([0, 1, 2], trigger: true) { selected in
                    VStack(spacing: 2) {
                        ForEach(names.indices, id: \.self) { i in
                            HStack {
                                Label(names[i], systemImage: "list.bullet")
                                Spacer()
                                Text("\(counts[i])").foregroundStyle(.secondary).monospacedDigit()
                            }
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background {
                                if i == selected {
                                    RoundedRectangle(cornerRadius: 7).fill(.tint.opacity(0.18))
                                }
                            }
                        }
                    }
                } animation: { _ in .smooth(duration: 0.4).delay(1.2) }
            }
        }
    }
}

struct TasksIllustration: View {
    var body: some View {
        MiniWindow {
            PhaseAnimator([false, true], trigger: true) { done in
                VStack(alignment: .leading, spacing: 12) {
                    MiniTask(title: "Send the roadmap", done: done)
                    MiniTask(title: "Pick a frame for the photo", done: false, thumbnails: true)
                    MiniTask(title: "Renew passport", done: false)
                }
            } animation: { _ in .smooth(duration: 0.35).delay(1.4) }
        }
    }
}

struct MiniTask: View {
    let title: String
    let done: Bool
    var thumbnails = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                .contentTransition(.symbolEffect(.replace.downUp))
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .strikethrough(done, color: .secondary)
                    .foregroundStyle(done ? .secondary : .primary)
                if thumbnails {
                    HStack(spacing: 6) {
                        thumb([.orange, .pink])
                        thumb([.teal, .blue], video: true)
                    }
                }
            }
            Spacer()
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.quaternary)
        }
        .font(.system(size: 13))
    }

    private func thumb(_ colors: [Color], video: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 44, height: 32)
            .overlay {
                if video {
                    Image(systemName: "play.fill").font(.system(size: 8)).foregroundStyle(.white)
                }
            }
    }
}

struct SearchIllustration: View {
    private let query = "milk"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // A faint backdrop with the command palette floating over it, like the real thing.
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 16)
                .fill(.primary.opacity(0.04))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.primary.opacity(0.06)))
                .frame(width: 400, height: 200)
            palette
                .padding(.top, 22)
        }
    }

    private var palette: some View {
        PhaseAnimator(Array(0...query.count), trigger: true) { typed in
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    Text(typed == 0 ? "Search tasks" : String(query.prefix(typed)))
                        .foregroundStyle(typed == 0 ? .tertiary : .primary)
                    Spacer()
                    HStack(spacing: 4) {
                        chip("All Lists", active: true)
                        chip("This List", active: false)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

                Divider().opacity(0.6)

                HStack(spacing: 8) {
                    Image(systemName: "circle").foregroundStyle(.tertiary)
                    Text("Oat milk")
                    Spacer()
                    Text("Groceries").font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.tint.opacity(0.18), in: .rect(cornerRadius: 7))
                .padding(6)
                .opacity(typed == query.count ? 1 : 0)
            }
            .font(.system(size: 13))
            .frame(width: 340)
            .background(Theme.panel(scheme), in: .rect(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.panelBorder(scheme))
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.18), radius: 24, y: 12)
        } animation: { typed in
            typed == 0 ? .easeOut(duration: 0.2).delay(1.6) : .easeOut(duration: 0.12).delay(0.14)
        }
    }

    private func chip(_ title: String, active: Bool) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(active ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.clear), in: .capsule)
            .foregroundStyle(active ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
    }
}

struct CleanupPicker: View {
    @Binding var selection: CleanupInterval
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            ForEach(CleanupInterval.allCases) { option in
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selection = option }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: icon(for: option))
                            .font(.system(size: 22))
                            .foregroundStyle(selection == option ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        Text(option.title)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .frame(width: 108, height: 96)
                    .background(Theme.panel(scheme), in: .rect(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(selection == option ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.08)),
                                          lineWidth: selection == option ? 2 : 1)
                    }
                    .contentShape(.rect(cornerRadius: 14))
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private func icon(for option: CleanupInterval) -> String {
        switch option {
        case .never: "infinity"
        case .day: "sun.max"
        case .week: "calendar"
        case .month: "calendar.badge.clock"
        }
    }
}
