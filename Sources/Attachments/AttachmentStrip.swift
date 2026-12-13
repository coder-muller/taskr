import AppKit
import QuickLook
import SwiftUI

/// The thumbnails under a task. Takes values and closures only, so the row stays equatable.
struct AttachmentStrip: View {
    let attachments: [Attachment]
    let directory: URL
    var onRemove: (Attachment) -> Void

    @State private var previewURL: URL?

    var body: some View {
        let urls = attachments.map { directory.appending(path: $0.fileName) }
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Array(zip(attachments, urls)), id: \.0.id) { attachment, url in
                    RemovableThumbnail(url: url, isVideo: attachment.kind == .video) {
                        previewURL = url
                    } onRemove: {
                        onRemove(attachment)
                    }
                    .contextMenu {
                        Button("Quick Look") { previewURL = url }
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        Divider()
                        Button("Remove Attachment", role: .destructive) { onRemove(attachment) }
                    }
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.never)
        .quickLookPreview($previewURL, in: urls)
    }
}

/// A thumbnail that opens on click and shows a remove button while hovered.
struct RemovableThumbnail: View {
    let url: URL
    let isVideo: Bool
    var onOpen: () -> Void
    var onRemove: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: onOpen) {
            Thumbnail(url: url, isVideo: isVideo)
        }
        .buttonStyle(PressableStyle())
        .overlay(alignment: .topTrailing) {
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 16, height: 16)
                    .background(.black.opacity(0.65), in: .circle)
                    .overlay(Circle().strokeBorder(.white.opacity(0.25)))
                    .contentShape(.circle)
            }
            .buttonStyle(PressableStyle(scale: 0.85))
            .help("Remove attachment")
            .padding(3)
            .opacity(hovering ? 1 : 0)
            .scaleEffect(hovering ? 1 : 0.8)
            .allowsHitTesting(hovering)
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
