#if DEBUG
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The pictures in the demo data (board covers and a project banner), drawn in code so the repository carries no stock
/// photos. Coordinates have their origin at the bottom left.
enum DemoArtwork {
    static func png(_ name: String) -> Data? {
        switch name {
        case "cover-9001": render(width: 900, height: 420, draw: homePage)
        case "cover-9002": render(width: 900, height: 420, draw: palette)
        case "cover-9003": render(width: 900, height: 420, draw: studio)
        case "background-7": render(width: 1600, height: 640, draw: lisbon)
        default: nil
        }
    }

    private static func render(width: Int, height: Int, draw: (CGContext, CGSize) -> Void) -> Data? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        draw(context, CGSize(width: width, height: height))
        let data = NSMutableData()
        guard let image = context.makeImage(),
              let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }

    private static func colour(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255,
            alpha: alpha
        )
    }

    private static func gradient(_ context: CGContext, _ size: CGSize, bottom: Int, top: Int) {
        guard let fill = CGGradient(colorsSpace: nil, colors: [colour(bottom), colour(top)] as CFArray, locations: [0, 1]) else { return }
        context.drawLinearGradient(fill, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
    }

    private static func block(_ context: CGContext, _ rect: CGRect, _ hex: Int, radius: CGFloat = 0, alpha: CGFloat = 1) {
        context.setFillColor(colour(hex, alpha))
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }

    private static func disc(_ context: CGContext, _ centre: CGPoint, _ radius: CGFloat, _ hex: Int) {
        context.setFillColor(colour(hex))
        context.fillEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }

    /// A wireframe of a home page.
    private static func homePage(_ context: CGContext, _ size: CGSize) {
        gradient(context, size, bottom: 0xc4b5fd, top: 0xede9fe)
        block(context, CGRect(x: 130, y: -40, width: 640, height: 400), 0xffffff, radius: 22)
        for (index, hex) in [0xf87171, 0xfbbf24, 0x34d399].enumerated() {
            disc(context, CGPoint(x: 166 + CGFloat(index) * 28, y: 328), 8, hex)
        }
        block(context, CGRect(x: 170, y: 232, width: 250, height: 30), 0x4c1d95, radius: 8)
        block(context, CGRect(x: 170, y: 186, width: 190, height: 30), 0x4c1d95, radius: 8)
        block(context, CGRect(x: 170, y: 144, width: 220, height: 14), 0xddd6fe, radius: 7)
        block(context, CGRect(x: 170, y: 86, width: 130, height: 38), 0x8b5cf6, radius: 19)
        block(context, CGRect(x: 470, y: 86, width: 260, height: 190), 0xf5f3ff, radius: 16)
        disc(context, CGPoint(x: 600, y: 180), 62, 0xa78bfa)
        disc(context, CGPoint(x: 640, y: 150), 40, 0xf9a8d4)
    }

    /// Colour swatches.
    private static func palette(_ context: CGContext, _ size: CGSize) {
        let columns = [0x4c1d95, 0x8b5cf6, 0xc4b5fd, 0xfde68a, 0xfb7185]
        let width = size.width / CGFloat(columns.count)
        for (index, hex) in columns.enumerated() {
            block(context, CGRect(x: CGFloat(index) * width, y: 0, width: width + 1, height: size.height), hex)
        }
    }

    /// A lamp, a desk and a plant against a warm wall.
    private static func studio(_ context: CGContext, _ size: CGSize) {
        gradient(context, size, bottom: 0xfed7aa, top: 0xffedd5)
        block(context, CGRect(x: 80, y: 190, width: 210, height: 180), 0xe0f2fe, radius: 10)
        block(context, CGRect(x: 181, y: 190, width: 8, height: 180), 0xffffff)
        block(context, CGRect(x: 0, y: 0, width: size.width, height: 70), 0x9a3412)
        block(context, CGRect(x: 340, y: 70, width: 250, height: 24), 0x7c2d12, radius: 6)
        block(context, CGRect(x: 380, y: 94, width: 170, height: 110), 0x334155, radius: 10)
        block(context, CGRect(x: 716, y: 70, width: 74, height: 80), 0xffffff, radius: 12)
        for (offset, height) in [(-46, 210), (0, 260), (46, 200)] {
            disc(context, CGPoint(x: 753 + CGFloat(offset), y: CGFloat(height)), 48, 0x15803d)
        }
        block(context, CGRect(x: 748, y: 140, width: 10, height: 110), 0x166534)
    }

    /// Rooftops on a hill at sunset, over the river.
    private static func lisbon(_ context: CGContext, _ size: CGSize) {
        gradient(context, size, bottom: 0xfdba74, top: 0x7dd3fc)
        disc(context, CGPoint(x: 1180, y: 380), 92, 0xfff7ed)
        block(context, CGRect(x: 0, y: 0, width: size.width, height: 190), 0x0e7490)
        block(context, CGRect(x: 1000, y: 120, width: 360, height: 8), 0xfef3c7, radius: 4, alpha: 0.7)
        block(context, CGRect(x: 1070, y: 84, width: 220, height: 8), 0xfef3c7, radius: 4, alpha: 0.5)
        let walls = [0xfef3c7, 0xffffff, 0xfbcfe8, 0xfde68a, 0xdbeafe, 0xffffff, 0xfecaca, 0xfef3c7]
        for row in 0..<3 {
            for (index, _) in walls.enumerated() {
                let wall = walls[(index + row * 3) % walls.count]
                let left = CGFloat(index) * 118 - CGFloat(row) * 46
                // The street climbs to the left, and nearer rows stand lower.
                let base = 250 - CGFloat(row) * 110 - CGFloat(index) * 14
                house(context, CGRect(x: left, y: base - 160, width: 112, height: 300 + CGFloat((index * 37) % 50)), wall: wall)
            }
        }
    }

    private static func house(_ context: CGContext, _ rect: CGRect, wall: Int) {
        block(context, rect, wall)
        context.setFillColor(colour(0xc2410c))
        context.move(to: CGPoint(x: rect.minX - 6, y: rect.maxY))
        context.addLine(to: CGPoint(x: rect.midX, y: rect.maxY + 42))
        context.addLine(to: CGPoint(x: rect.maxX + 6, y: rect.maxY))
        context.fillPath()
        for column in 0..<2 {
            let left = rect.minX + 22 + CGFloat(column) * 44
            block(context, CGRect(x: left, y: rect.maxY - 58, width: 24, height: 36), 0x155e75, radius: 3)
        }
    }
}
#endif
