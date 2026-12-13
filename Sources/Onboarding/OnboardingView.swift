import SwiftUI

struct OnboardingView: View {
    /// Called with the name of the first list, or nil when skipped.
    var onFinish: (String?) -> Void

    @AppStorage("cleanupInterval") private var cleanup = CleanupInterval.never
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var step = 0
    @State private var forward = true
    @State private var firstListName = ""
    @FocusState private var nameFocused: Bool

    private let lastStep = 5

    var body: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 24)
            ZStack {
                stepContent
                    .id(step)
                    .transition(stepTransition)
            }
            .frame(maxWidth: 520)
            Spacer(minLength: 24)
            footer
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.chrome(scheme))
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.return) { advance(); return .handled }
        .onKeyPress(.leftArrow) { guard !nameFocused else { return .ignored }; back(); return .handled }
        .onKeyPress(.rightArrow) {
            // The last step finishes onboarding; only Return or the button should do that.
            guard !nameFocused, step < lastStep else { return .ignored }
            advance()
            return .handled
        }
        .onExitCommand { onFinish(nil) }
    }

    // MARK: Chrome

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0...lastStep, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(width: i == step ? 22 : 6, height: 6)
                }
            }
            .animation(.smooth(duration: 0.35), value: step)
            Spacer()
            if step < lastStep {
                Button("Skip") { onFinish(nil) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .keyboardShortcut(.cancelAction)
            }
        }
    }

    private var footer: some View {
        HStack {
            if step > 0 {
                Button("Back", action: back)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: advance) {
                HStack(spacing: 8) {
                    Text(primaryTitle)
                    Text("⏎").foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
    }

    private var primaryTitle: String {
        switch step {
        case 0: "Get started"
        case lastStep: "Start using Taskr"
        default: "Continue"
        }
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        // Forward: new content enters from the right, old leaves to the left. Back mirrors it.
        // Exits are shorter than entrances.
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: forward ? 28 : -28)),
            removal: .opacity.combined(with: .offset(x: forward ? -16 : 16)).animation(.easeOut(duration: 0.16))
        )
    }

    // MARK: Steps

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 0:
            StepLayout(title: "Welcome to Taskr",
                       message: "A quiet place for the things you need to do. Here’s how it works, in under a minute.") {
                AppMark()
            }
        case 1:
            StepLayout(title: "Lists keep things apart",
                       message: "Work, home, groceries. Each list has its own tasks. Hide the sidebar when you want to focus.") {
                ListsIllustration()
            }
        case 2:
            StepLayout(title: "Check it off, drag it around",
                       message: "Drag tasks into the order you want. Drop a file anywhere to start a new task, or onto a task to attach it.") {
                TasksIllustration()
            }
        case 3:
            StepLayout(title: "Find anything",
                       message: "Press ⌘K to search every list at once, or just this one.") {
                SearchIllustration()
            }
        case 4:
            StepLayout(title: "Keep it tidy",
                       message: "Completed tasks can clear themselves out. You can change this later in Settings.") {
                CleanupPicker(selection: $cleanup)
            }
        default:
            StepLayout(title: "Name your first list",
                       message: "You can add more lists, rename them and reorder them in the sidebar.") {
                TextField("Personal", text: $firstListName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .medium))
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 20)
                    .frame(width: 320)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
                    .focused($nameFocused)
                    .onSubmit(advance)
                    .onAppear { nameFocused = true }
            }
        }
    }

    // MARK: Navigation

    private func advance() {
        if step == lastStep {
            let name = firstListName.trimmingCharacters(in: .whitespacesAndNewlines)
            onFinish(name.isEmpty ? "Personal" : name)
            return
        }
        forward = true
        withAnimation(.smooth(duration: 0.5)) { step += 1 }
    }

    private func back() {
        guard step > 0 else { return }
        forward = false
        withAnimation(.smooth(duration: 0.5)) { step -= 1 }
    }
}

// MARK: - Layout

private struct StepLayout<Art: View>: View {
    let title: String
    let message: String
    @ViewBuilder var art: Art

    var body: some View {
        VStack(spacing: 28) {
            Reveal(delay: 0, distance: 18) {
                art.frame(height: 220)
            }
            VStack(spacing: 10) {
                Reveal(delay: 0.07, distance: 10) {
                    Text(title)
                        .font(.system(size: 30, weight: .semibold))
                        .tracking(-0.5)
                }
                Reveal(delay: 0.12, distance: 6) {
                    Text(message)
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .frame(maxWidth: 420)
                }
            }
        }
    }
}

/// Fades and lifts its content in once, on appear.
private struct Reveal<Content: View>: View {
    let delay: Double
    let distance: CGFloat
    @ViewBuilder var content: Content
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            .onAppear {
                withAnimation(.smooth(duration: 0.55).delay(reduceMotion ? 0 : delay)) { shown = true }
            }
    }
}
