import XCTest
@testable import CriaKit

final class ThemeTokensTests: XCTestCase {
    func testWhiteAndBlack() {
        let white = ColorSpec.oklch(100, 0, 0).rgb
        XCTAssertEqual(white.red, 1, accuracy: 0.001)
        XCTAssertEqual(white.green, 1, accuracy: 0.001)
        XCTAssertEqual(white.blue, 1, accuracy: 0.001)
        let black = ColorSpec.oklch(0, 0, 0).rgb
        XCTAssertEqual(black, RGBColor(red: 0, green: 0, blue: 0))
    }

    func testMidGreyMatchesReference() {
        let grey = ColorSpec.oklch(50, 0, 0).rgb
        XCTAssertEqual(grey.red, 0.3885, accuracy: 0.002)
        XCTAssertEqual(grey.green, grey.red, accuracy: 0.0001)
    }

    func testHexSpec() {
        let rgb = ColorSpec.hex(0x643B9F).rgb
        XCTAssertEqual(rgb.red, 100.0 / 255, accuracy: 0.0001)
        XCTAssertEqual(rgb.green, 59.0 / 255, accuracy: 0.0001)
        XCTAssertEqual(rgb.blue, 159.0 / 255, accuracy: 0.0001)
    }

    func testEveryTokenIsDefined() {
        let fallback = ThemePair(light: .hex(0), dark: .hex(0xFFFFFF))
        for token in ThemeToken.allCases {
            XCTAssertNotEqual(token.pair, fallback, "\(token) missing from the table")
        }
        XCTAssertNotEqual(ThemeToken.background.pair.light, ThemeToken.background.pair.dark)
        XCTAssertEqual(ThemeToken.primary.pair.light, .hex(0x643B9F))
    }

    func testDarkBackgroundIsDarkerThanLight() {
        let pair = ThemeToken.background.pair
        XCTAssertLessThan(pair.dark.rgb.red, pair.light.rgb.red)
    }

    func testChromaticColoursStayInGamut() {
        for token in ThemeToken.allCases {
            for spec in [token.pair.light, token.pair.dark] {
                let rgb = spec.rgb
                for channel in [rgb.red, rgb.green, rgb.blue] {
                    XCTAssertTrue((0...1).contains(channel), "\(token) out of gamut")
                }
            }
        }
    }

    private static let priorities: [ThemeToken] = [
        .priorityLow, .priorityMedium, .priorityHigh, .priorityUrgent, .priorityCritical
    ]
    private static let texts: [ThemeToken] = [.mutedForeground, .successText, .warningText, .infoText]
    private static let surfaces: [ThemeToken] = [.background, .cell, .grouped]

    /// Relative luminance of a token. Works from tokens, because macOS has a `ColorSpec` of its own and the bare type
    /// name is ambiguous there.
    private func luminance(_ token: ThemeToken, isDark: Bool, highContrast: Bool) -> Double {
        func linearised(_ channel: Double) -> Double {
            if channel <= 0.04045 { return channel / 12.92 }
            return pow((channel + 0.055) / 1.055, 2.4)
        }
        let rgb = token.spec(isDark: isDark, highContrast: highContrast).rgb
        let red: Double = 0.2126 * linearised(rgb.red)
        let green: Double = 0.7152 * linearised(rgb.green)
        let blue: Double = 0.0722 * linearised(rgb.blue)
        return red + green + blue
    }

    /// Graphics need 3:1 and text 4.5:1; with Increase Contrast on, 4.5:1 and 7:1.
    func testContrastOnEverySurface() {
        for highContrast in [false, true] {
            for isDark in [false, true] {
                func assertContrast(_ token: ThemeToken, on surface: ThemeToken, atLeast minimum: Double) {
                    let first = luminance(token, isDark: isDark, highContrast: highContrast)
                    let second = luminance(surface, isDark: isDark, highContrast: highContrast)
                    let ratio: Double = (max(first, second) + 0.05) / (min(first, second) + 0.05)
                    XCTAssertGreaterThanOrEqual(
                        ratio, minimum, "\(token) on \(surface), dark \(isDark), high contrast \(highContrast)"
                    )
                }
                for surface in Self.surfaces {
                    for token in Self.priorities { assertContrast(token, on: surface, atLeast: highContrast ? 4.5 : 3) }
                    for token in Self.texts { assertContrast(token, on: surface, atLeast: highContrast ? 7 : 4.5) }
                }
                for token in Self.priorities { assertContrast(.priorityForeground, on: token, atLeast: 3) }
                if highContrast { assertContrast(.border, on: .background, atLeast: 3) }
            }
        }
    }

    func testPriorityScale() {
        XCTAssertNil(ThemeToken.priority(0))
        XCTAssertEqual(ThemeToken.priority(1), .priorityLow)
        XCTAssertEqual(ThemeToken.priority(5), .priorityCritical)
        XCTAssertNil(ThemeToken.priority(6))
    }

    /// Handoff: grouped light is about #F4F3F0, cell dark about #1C1A21.
    func testNativeSurfacesMatchHandoff() {
        let grouped = ThemeToken.grouped.pair.light.rgb
        XCTAssertEqual(grouped.red * 255, 244, accuracy: 2)
        XCTAssertEqual(grouped.blue * 255, 240, accuracy: 2)
        let cell = ThemeToken.cell.pair.dark.rgb
        XCTAssertEqual(cell.red * 255, 28, accuracy: 2)
        XCTAssertEqual(cell.blue * 255, 33, accuracy: 2)
    }
}
