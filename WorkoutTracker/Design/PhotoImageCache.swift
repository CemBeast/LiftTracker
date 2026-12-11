//
//  PhotoImageCache.swift
//  WorkoutTracker
//

import ImageIO
import UIKit

/// Decodes progress photos at the size they're shown and keeps them in
/// memory, so a calendar of thumbnails never decodes a 2048 px JPEG per cell.
///
/// `NSCache` is thread-safe and drops entries under memory pressure, which is
/// all the policy this needs. Keyed by path + size: a thumbnail and the
/// full-screen copy of one photo are different entries.
nonisolated final class PhotoImageCache: @unchecked Sendable {
    static let shared = PhotoImageCache()

    private let cache = NSCache<NSString, UIImage>()

    init() {
        cache.countLimit = 120
    }

    func image(for url: URL, maxPixel: CGFloat) -> UIImage? {
        let key = "\(url.path)#\(Int(maxPixel))" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixel,
              ] as CFDictionary)
        else { return nil }
        let image = UIImage(cgImage: cg)
        cache.setObject(image, forKey: key)
        return image
    }
}
