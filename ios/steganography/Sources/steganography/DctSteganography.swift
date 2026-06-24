import Foundation
import UIKit

enum DctSteganography {
    private static let magic: [UInt8] = [0x53, 0x54, 0x47, 0x32]
    private static let robustHeaderLen = 20
    private static let jpegQuality: Double = 0.92

    static func embedPng(pngBytes: Data, data: Data) throws -> Data {
        guard data.count >= robustHeaderLen else {
            throw NSError(domain: "steganography", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PAYLOAD"])
        }
        for i in 0 ..< 4 where data[i] != magic[i] {
            throw NSError(domain: "steganography", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PAYLOAD"])
        }

        let isJpeg = pngBytes.count >= 3
            && pngBytes[0] == 0xFF
            && pngBytes[1] == 0xD8
            && pngBytes[2] == 0xFF

        if isJpeg {
            guard let image = UIImage(data: pngBytes), let cg = image.cgImage else {
                throw NSError(domain: "steganography", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
            }
            let w = cg.width
            let h = cg.height
            if w < 8 || h < 8 {
                throw NSError(domain: "steganography", code: 4,
                              userInfo: [NSLocalizedDescriptionKey: "IMAGE_TOO_SMALL"])
            }
            if data.count * 8 > (w / 8) * (h / 8) {
                throw NSError(domain: "steganography", code: 2,
                              userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
            }
            guard let out = JpegCoefNative.embedPayload(jpegIn: pngBytes, payload: data) else {
                throw NSError(domain: "steganography", code: 3,
                              userInfo: [NSLocalizedDescriptionKey: "EMBED_FAILED"])
            }
            return out
        }

        guard let image = UIImage(data: pngBytes), let cg = image.cgImage else {
            throw NSError(domain: "steganography", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }
        let w = cg.width
        let h = cg.height
        if w < 8 || h < 8 {
            throw NSError(domain: "steganography", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "IMAGE_TOO_SMALL"])
        }
        if data.count * 8 > (w / 8) * (h / 8) {
            throw NSError(domain: "steganography", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
        }
        guard let jpegBytes = image.jpegData(compressionQuality: jpegQuality) else {
            throw NSError(domain: "steganography", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }
        guard let out = JpegCoefNative.embedPayload(jpegIn: jpegBytes, payload: data) else {
            throw NSError(domain: "steganography", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "EMBED_FAILED"])
        }
        return out
    }

    static func extractPng(pngBytes: Data) -> Data? {
        guard pngBytes.count >= 3,
              pngBytes[0] == 0xFF,
              pngBytes[1] == 0xD8,
              pngBytes[2] == 0xFF else {
            SteganographyLog.warn("dct extract: input is not JPEG (\(SteganographyLog.carrierKind(pngBytes)))")
            return nil
        }
        guard let header = JpegCoefNative.extractPayload(jpegIn: pngBytes, maxBytes: robustHeaderLen),
              header.count == robustHeaderLen else {
            SteganographyLog.warn("dct extract: failed to read \(robustHeaderLen)-byte header")
            return nil
        }
        for i in 0 ..< 4 where header[i] != magic[i] {
            SteganographyLog.warn("dct extract: bad magic \(SteganographyLog.magicLabel(header)) expected STG2")
            return nil
        }
        let encodedLen =
            (Int(header[12]) & 0xFF) << 24 |
            (Int(header[13]) & 0xFF) << 16 |
            (Int(header[14]) & 0xFF) << 8 |
            (Int(header[15]) & 0xFF)
        if encodedLen < 0 || robustHeaderLen + encodedLen > 1_000_000 {
            SteganographyLog.warn("dct extract: invalid encodedLen=\(encodedLen)")
            return nil
        }
        SteganographyLog.debug("dct extract: encodedLen=\(encodedLen) total=\(robustHeaderLen + encodedLen)")
        return JpegCoefNative.extractPayload(jpegIn: pngBytes,
                                             maxBytes: robustHeaderLen + encodedLen)
    }
}
