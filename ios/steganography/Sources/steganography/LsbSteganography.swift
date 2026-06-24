import Foundation

enum LsbSteganography {
    private static let magic: [UInt8] = [0x53, 0x54, 0x47, 0x31]

    static func embedPng(pngBytes: Data, data: Data) throws -> Data {
        // LSB lives in pixel LSBs — JPEG recompression destroys them. Always emit PNG.
        let inputJpeg = PngBitmap.isJpegCarrier(pngBytes)
        if inputJpeg {
            SteganographyLog.warn("lsb embed: JPEG input will be saved as PNG (LSB requires lossless output)")
        }
        guard let decoded = PngBitmap.decodePng(pngBytes) else {
            throw NSError(domain: "steganography", code: 1, userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }
        var pixels = decoded.pixels
        let w = decoded.width
        let h = decoded.height
        let totalBits = data.count * 8
        if w == 0 || h == 0 || totalBits > w * h * 3 {
            throw NSError(domain: "steganography", code: 2, userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
        }
        var bitIndex = 0
        outer: for y in 0 ..< h {
            for x in 0 ..< w {
                if bitIndex >= totalBits { break outer }
                let idx = y * w + x
                var p = Int(pixels[idx])
                var r = (p >> 16) & 0xFF
                var g = (p >> 8) & 0xFF
                var b = p & 0xFF
                let a = p & -0x1000000
                for ch in 0 ... 2 {
                    if bitIndex >= totalBits { break }
                    let byte = Int(data[bitIndex / 8])
                    let bit = (byte >> (7 - (bitIndex % 8))) & 1
                    switch ch {
                    case 0: r = (r & 0xFE) | bit
                    case 1: g = (g & 0xFE) | bit
                    case 2: b = (b & 0xFE) | bit
                    default: break
                    }
                    bitIndex += 1
                }
                pixels[idx] = Int32(a | (r << 16) | (g << 8) | b)
            }
        }
        if bitIndex < totalBits {
            throw NSError(domain: "steganography", code: 2, userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
        }
        guard let out = PngBitmap.encodeArgb(pixels: pixels, width: w, height: h, asJpeg: false) else {
            throw NSError(domain: "steganography", code: 3, userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }
        return out
    }

    static func extractPng(pngBytes: Data) -> Data? {
        guard let decoded = PngBitmap.decodePng(pngBytes) else {
            SteganographyLog.warn("lsb extract: decode failed carrier=\(SteganographyLog.carrierKind(pngBytes))")
            return nil
        }
        let pixels = decoded.pixels
        let w = decoded.width
        let h = decoded.height
        SteganographyLog.debug("lsb extract: \(w)x\(h) carrier=\(SteganographyLog.carrierKind(pngBytes))")
        if PngBitmap.isJpegCarrier(pngBytes) {
            SteganographyLog.warn("lsb extract: JPEG carrier — LSB is usually destroyed by JPEG compression; use PNG from LSB embed")
        }
        var bits: [Int] = []
        bits.reserveCapacity(w * h * 3)
        for y in 0 ..< h {
            for x in 0 ..< w {
                let p = Int(pixels[y * w + x])
                let r = (p >> 16) & 0xFF
                let g = (p >> 8) & 0xFF
                let b = p & 0xFF
                bits.append(r & 1)
                bits.append(g & 1)
                bits.append(b & 1)
            }
        }
        if bits.count < 64 { return nil }
        let header = bitsToBytes(bits: bits, startBit: 0, byteCount: 8)
        guard header.count == 8 else { return nil }
        if header[0] != magic[0] || header[1] != magic[1] || header[2] != magic[2] || header[3] != magic[3] {
            SteganographyLog.warn("lsb extract: bad magic \(SteganographyLog.magicLabel(Data(header))) expected STG1")
            return nil
        }
        let len =
            (Int(header[4]) & 0xFF) << 24 |
            (Int(header[5]) & 0xFF) << 16 |
            (Int(header[6]) & 0xFF) << 8 |
            (Int(header[7]) & 0xFF)
        if len < 0 || 8 + len > 100_000_000 {
            SteganographyLog.warn("lsb extract: invalid len=\(len)")
            return nil
        }
        let totalBytes = 8 + len
        if totalBytes * 8 > bits.count {
            SteganographyLog.warn("lsb extract: truncated len=\(len) bits=\(bits.count)")
            return nil
        }
        SteganographyLog.debug("lsb extract ok payloadLen=\(len)")
        return bitsToBytes(bits: bits, startBit: 0, byteCount: totalBytes)
    }

    private static func bitsToBytes(bits: [Int], startBit: Int, byteCount: Int) -> Data {
        var out = [UInt8](repeating: 0, count: byteCount)
        for i in 0 ..< byteCount {
            var v = 0
            for j in 0 ... 7 {
                v = (v << 1) | bits[startBit + i * 8 + j]
            }
            out[i] = UInt8(truncatingIfNeeded: v)
        }
        return Data(out)
    }
}
