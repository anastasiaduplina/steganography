import UIKit
import CoreGraphics

enum PngBitmap {
    static func isJpegCarrier(_ data: Data) -> Bool {
        guard data.count >= 4 else { return false }
        var b = [UInt8](repeating: 0, count: 4)
        data.copyBytes(to: &b, count: 4)
        return b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF
    }

    static func decodePng(_ png: Data) -> (pixels: [Int32], width: Int, height: Int)? {
        guard let image = UIImage(data: png),
              let cg = image.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        guard let ctx = CGContext(
            data: &bytes,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var pixels = [Int32](repeating: 0, count: w * h)
        for i in 0 ..< (w * h) {
            let o = i * 4
            let r = Int32(bytes[o])
            let g = Int32(bytes[o + 1])
            let b = Int32(bytes[o + 2])
            let a = Int32(bytes[o + 3])
            pixels[i] = (a << 24) | (r << 16) | (g << 8) | b
        }
        return (pixels, w, h)
    }

    static func encodeArgbPng(pixels: [Int32], width w: Int, height h: Int) -> Data? {
        encodeArgb(pixels: pixels, width: w, height: h, asJpeg: false)
    }

    static func encodeArgb(pixels: [Int32], width w: Int, height h: Int, asJpeg: Bool, jpegQuality: Double = 0.92) -> Data? {
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0 ..< (w * h) {
            let p = Int(pixels[i])
            let a = (p >> 24) & 0xFF
            let r = (p >> 16) & 0xFF
            let g = (p >> 8) & 0xFF
            let b = p & 0xFF
            let o = i * 4
            bytes[o] = UInt8(r)
            bytes[o + 1] = UInt8(g)
            bytes[o + 2] = UInt8(b)
            bytes[o + 3] = UInt8(a)
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        guard let ctx = CGContext(
            data: &bytes,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ),
        let cg = ctx.makeImage() else { return nil }
        let ui = UIImage(cgImage: cg)
        if asJpeg {
            let q = max(0.01, min(1.0, jpegQuality))
            return ui.jpegData(compressionQuality: q)
        }
        return ui.pngData()
    }
}
