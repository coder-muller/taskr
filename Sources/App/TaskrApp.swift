import SwiftUI

@main
struct TaskrApp: App {
    var body: some Scene {
        Window("Taskr", id: "main") {
            PlaceholderView()
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 980, height: 660)
    }
}

private struct PlaceholderView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checklist")
                .font(.system(size: 48, weight: .regular))
                .foregroundStyle(.secondary)
                .padding(.bottom, 4)
            Text("Taskr")
                .font(.title2.weight(.semibold))
            Text("Your lists will live here.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
