import AppKit
import ImageIO

/// A thumbnail that can safely cross a concurrency boundary.
nonisolated struct PreviewImage: @unchecked Sendable {
    let image: NSImage
}

nonisolated enum PreviewLoader {
    /// Decodes a small thumbnail instead of the full image so memory stays flat
    /// even for very large wallpapers.
    nonisolated static func loadThumbnail(
        for url: URL,
        maxPixelSize: Int = 1200
    ) -> PreviewImage? {
        guard
            let source = CGImageSourceCreateWithURL(
                url as CFURL,
                [kCGImageSourceShouldCache: false] as CFDictionary
            )
        else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]

        guard
            let image = CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                options as CFDictionary
            )
        else {
            return nil
        }

        return PreviewImage(
            image: NSImage(
                cgImage: image,
                size: NSSize(width: image.width, height: image.height)
            )
        )
    }
}
