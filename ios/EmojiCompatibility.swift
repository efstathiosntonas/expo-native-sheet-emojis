import Foundation

extension OperatingSystemVersion {
    // iOS release cutoffs, newest first. Source: https://emojipedia.org/apple
    var maxSupportedEmojiVersion: Double {
        let version = (majorVersion, minorVersion)
        if version >= (18, 4) { return 16.0 }
        if version >= (17, 4) { return 15.1 }
        if version >= (16, 4) { return 15.0 }
        if version >= (15, 4) { return 14.0 }
        return 13.1
    }
}
