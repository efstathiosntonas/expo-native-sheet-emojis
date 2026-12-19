// swiftc ios/EmojiCompatibility.swift tests/EmojiCompatibilityTests.swift -o /tmp/emoji-compatibility && /tmp/emoji-compatibility
import Foundation

@main
struct EmojiCompatibilityTests {
    static func main() {
        let cases: [(Int, Int, Double)] = [
            (15, 3, 13.1), (15, 4, 14.0),
            (16, 3, 14.0), (16, 4, 15.0),
            (17, 3, 15.0), (17, 4, 15.1),
            (18, 3, 15.1), (18, 4, 16.0),
            (26, 0, 16.0), (27, 0, 16.0),
        ]
        for (major, minor, expected) in cases {
            let os = OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
            precondition(os.maxSupportedEmojiVersion == expected, "Unexpected emoji version for iOS \(major).\(minor)")
        }
    }
}
