import UIKit

enum TelegramRobust2Steganography {

    private static let magic: [UInt8] = [0x53, 0x54, 0x47, 0x32]
    private static let telegramMaxSide: Int = 1280
    private static let telegramJpegQ: CGFloat = 0.80

    static func embedPng(pngBytes: Data, data: Data) throws -> Data {
        guard data.count >= 8,
              data[0] == magic[0], data[1] == magic[1],
              data[2] == magic[2], data[3] == magic[3]
        else {
            throw StegoError.invalidPayload
        }

        guard let jpegBytes = toJpegQ80(pngBytes) else {
            throw StegoError.invalidPng
        }

        guard let result = JpegCoefNative.embedPayloadRobust2(jpegIn: jpegBytes, payload: data) else {
            throw StegoError.capacityExceeded
        }

        return result
    }

    static func extractPng(pngBytes: Data) -> Data? {
        guard let jpegBytes = toJpegQ80(pngBytes, label: "extract") else {
            SteganographyLog.warn("telegramRobust2 extract: toJpegQ80 failed")
            return nil
        }
        return JpegCoefNative.extractPayloadRobust2(jpegIn: jpegBytes)
    }

    private static func toJpegQ80(_ input: Data, label: String) -> Data? {
        guard let image = UIImage(data: input) else {
            SteganographyLog.warn("telegramRobust2 \(label): UIImage decode failed")
            return nil
        }
        let pixelW = image.cgImage?.width ?? Int(image.size.width * image.scale)
        let pixelH = image.cgImage?.height ?? Int(image.size.height * image.scale)
        guard pixelW > 0, pixelH > 0 else {
            SteganographyLog.warn("telegramRobust2 \(label): invalid dimensions \(pixelW)x\(pixelH)")
            return nil
        }

        let maxSide = max(pixelW, pixelH)
        let outImage: UIImage
        if maxSide > telegramMaxSide {
            let scale = Double(telegramMaxSide) / Double(maxSide)
            // Match Android: truncate to Int, minimum 8 px per side.
            let nw = max(8, Int(Double(pixelW) * scale))
            let nh = max(8, Int(Double(pixelH) * scale))
            let newSize = CGSize(width: nw, height: nh)
            SteganographyLog.debug(
                "telegramRobust2 \(label): resize \(pixelW)x\(pixelH) -> \(nw)x\(nh) q=\(telegramJpegQ)"
            )
            let renderer = UIGraphicsImageRenderer(size: newSize)
            outImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            SteganographyLog.debug(
                "telegramRobust2 \(label): no resize \(pixelW)x\(pixelH) q=\(telegramJpegQ)"
            )
            outImage = image
        }
        guard let jpeg = outImage.jpegData(compressionQuality: telegramJpegQ) else {
            SteganographyLog.warn("telegramRobust2 \(label): jpegData failed")
            return nil
        }
        SteganographyLog.debug("telegramRobust2 \(label): jpeg out \(jpeg.count)B head=\(SteganographyLog.hexPrefix(jpeg))")
        return jpeg
    }

    private static func toJpegQ80(_ input: Data) -> Data? {
        toJpegQ80(input, label: "embed")
    }

    private enum StegoError: Error, LocalizedError {
        case invalidPng
        case invalidPayload
        case capacityExceeded

        var errorDescription: String? {
            switch self {
            case .invalidPng: return "INVALID_PNG"
            case .invalidPayload: return "INVALID_PAYLOAD"
            case .capacityExceeded: return "CAPACITY_EXCEEDED"
            }
        }
    }
}
