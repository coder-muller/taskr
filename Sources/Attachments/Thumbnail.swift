import AppKit
import QuickLookThumbnailing
import SwiftUI

/// What a thumbnail needs to be generated: the file and the pixel size it will be shown at.
nonisolated struct ThumbnailRequest: Hashable, Sendable {
    let url: URL
    /// Longest side in points. The image is shown aspect-filled, so this is generous.
    let side: CGFloat
    let scale: CGFloat

    var pixels: CGFloat { side * scale }
}

/// Thumbnails come from `QLThumbnailGenerator`, which decodes at the requested size
/// (never the full image) and runs off the main actor. Results are kept in an `NSCache`
/// bounded by decoded bytes, and files that failed once are remembered so scrolling past
/// them doesn't ask QuickLook again.
nonisolated final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache()

    private final class Entry {
        let image: CGImage
        let pixels: CGFloat
        init(image: CGImage, pixels: CGFloat) {
            self.image = image
            self.pixels = pixels
        }
    }

    private let cache: NSCache<NSURL, Entry> = {
        let cache = NSCache<NSURL, Entry>()
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()

    /// Files QuickLook could not render (missing, corrupt, unsupported). Bounded like the other.
    private let failed: NSCache<NSURL, NSNumber> = {
        let cache = NSCache<NSURL, NSNumber>()
        cache.countLimit = 500
        return cache
    }()

    /// A cached image, only if it is at least as sharp as the request asks for.
    func cached(_ request: ThumbnailRequest) -> CGImage? {
        guard let entry = cache.object(forKey: request.url as NSURL), entry.pixels >= request.pixels else { return nil }
        return entry.image
    }

    @concurrent
    func thumbnail(for request: ThumbnailRequest) async -> CGImage? {
        if let hit = cached(request) { return hit }
        if failed.object(forKey: request.url as NSURL) != nil { return nil }
        let generator = QLThumbnailGenerator.Request(
            fileAt: request.url, size: CGSize(width: request.side, height: request.side),
            scale: request.scale, representationTypes: .thumbnail)
        do {
            let representation = try await QLThumbnailGenerator.shared.generateBestRepresentation(for: generator)
            let image = representation.cgImage
            cache.setObject(Entry(image: image, pixels: request.pixels), forKey: request.url as NSURL,
                            cost: image.bytesPerRow * image.height)
            return image
        } catch {
            if !(error is CancellationError) {
                failed.setObject(true, forKey: request.url as NSURL)
                Persistence.logger.error("No thumbnail for \(request.url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
            return nil
        }
    }
}

struct Thumbnail: View {
    @Environment(\.zoom) private var zoom
    @Environment(\.displayScale) private var displayScale
    let url: URL
    let isVideo: Bool
    @State private var image: CGImage?

    var body: some View {
        // A cached thumbnail is shown in the first pass, so it never fades in.
        let shown = image ?? ThumbnailCache.shared.cached(request)
        ZStack {
            Rectangle().fill(.quaternary)
            if let shown {
                Image(decorative: shown, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            }
            if isVideo {
                Image(systemName: "play.fill")
                    .font(.system(size: 10 * zoom, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(5 * zoom)
                    .background(.black.opacity(0.45), in: .circle)
            }
        }
        .frame(width: 56 * zoom, height: 42 * zoom)
        .clipShape(.rect(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.08))
        }
        // Starts when the thumbnail appears and is cancelled when it scrolls away.
        .task(id: request) {
            guard ThumbnailCache.shared.cached(request) == nil else { return }
            let generated = await ThumbnailCache.shared.thumbnail(for: request)
            guard !Task.isCancelled else { return }
            image = generated
        }
        .animation(.easeOut(duration: 0.15), value: image != nil)
    }

    private var request: ThumbnailRequest {
        ThumbnailRequest(url: url, side: (56 * zoom * 1.5).rounded(), scale: displayScale)
    }
}
