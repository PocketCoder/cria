import Foundation

/// Re-encodes a picked photo for the avatar upload. Vikunja only accepts formats it can decode (JPEG, PNG, GIF),
/// and the photo library hands out HEIC.
enum AvatarImage {
    /// Longest side after downscaling, in pixels.
    static let maxSide: CGFloat = 1024
    static let quality: CGFloat = 0.85

    /// JPEG data for any readable image, scaled down so its longest side is at most `maxSide`, with
    /// the photo's orientation applied. Nil when the data is not an image.
    @MainActor
    static func jpeg(from data: Data) -> Data? {
        JPEGReencoder.jpeg(from: data, maxSide: maxSide, quality: quality)
    }
}
