import Foundation

/// Native diagnostics for embed/extract. Visible in Xcode and `flutter run` console.
enum SteganographyLog {
    static func debug(_ message: String) {
        print("[steganography] \(message)")
    }

    static func warn(_ message: String) {
        print("[steganography] WARN \(message)")
    }

    static func hexPrefix(_ data: Data, count: Int = 8) -> String {
        data.prefix(count).map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    static func carrierKind(_ data: Data) -> String {
        guard data.count >= 4 else { return "too_short(\(data.count)B)" }
        if data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF { return "jpeg" }
        if data[0] == 0x89 && data[1] == 0x50 && data[2] == 0x4E && data[3] == 0x47 { return "png" }
        return "unknown(\(hexPrefix(data, count: 4)))"
    }

    static func magicLabel(_ data: Data) -> String {
        guard data.count >= 4 else { return "short" }
        let m = data.prefix(4).map { String(format: "%02X", $0) }.joined()
        switch m {
        case "53544731": return "STG1"
        case "53544732": return "STG2"
        case "53544734": return "STG4"
        default: return m
        }
    }

    static func methodName(_ method: Int) -> String {
        switch method {
        case 0: return "LSB"
        case 1: return "DCT"
        case 2: return "TelegramRobust2"
        case 3: return "DCTResidual"
        default: return "unknown(\(method))"
        }
    }
}
