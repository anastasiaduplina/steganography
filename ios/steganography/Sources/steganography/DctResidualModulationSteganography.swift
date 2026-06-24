import UIKit

enum DctResidualModulationSteganography {

    private static let magic: [UInt8] = [0x53, 0x54, 0x47, 0x34]
    private static let delta: Double = 28.0
    private static let lim: Double = 500.0
    private static let repetition = 7

    private static let pairs: [(Int, Int, Int, Int)] = [
        (0, 1, 1, 0),
        (0, 2, 2, 0),
        (1, 2, 2, 1),
        (1, 3, 3, 1),
    ]

    static func embedPng(pngBytes: Data, data: Data) throws -> Data {
        let outputJpeg = PngBitmap.isJpegCarrier(pngBytes)
        if data.count < 8
            || data[0] != magic[0] || data[1] != magic[1]
            || data[2] != magic[2] || data[3] != magic[3] {
            throw NSError(domain: "steganography", code: 5,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PAYLOAD"])
        }

        if outputJpeg {
            guard let out = JpegCoefNative.embedPayloadDrm(jpegIn: pngBytes, payload: data) else {
                throw NSError(domain: "steganography", code: 2,
                              userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
            }
            return out
        }

        guard let decoded = PngBitmap.decodePng(pngBytes) else {
            throw NSError(domain: "steganography", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }

        var pixels = decoded.pixels
        let w = decoded.width
        let h = decoded.height

        if w < 8 || h < 8 {
            throw NSError(domain: "steganography", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "IMAGE_TOO_SMALL"])
        }
        let bw = w / 8
        let bh = h / 8
        let blockCount = bw * bh
        let totalBits = data.count * 8
        if totalBits > blockCount / repetition {
            throw NSError(domain: "steganography", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "CAPACITY_EXCEEDED"])
        }

        var y = extractY(pixels: pixels, w: w, h: h)

        for bitIdx in 0 ..< totalBits {
            let byte = Int(data[data.index(data.startIndex, offsetBy: bitIdx / 8)])
            let bit = (byte >> (7 - (bitIdx % 8))) & 1
            for rep in 0 ..< repetition {
                let blockIdx = bitIdx * repetition + rep
                guard blockIdx < blockCount else { break }
                let bx = blockIdx % bw
                let by = blockIdx / bw
                let block = getYBlock(y: y, w: w, h: h, bx: bx, by: by)
                var f = dct2D(block)
                for (ua, va, ub, vb) in pairs {
                    embedBitInPair(&f, bit, ua, va, ub, vb)
                }
                putYBlock(y: &y, w: w, h: h, bx: bx, by: by, spatial: idct2D(f))
            }
        }

        applyYToRgb(pixels: &pixels, y: y, w: w, h: h)
        guard let out = PngBitmap.encodeArgb(
            pixels: pixels, width: w, height: h,
            asJpeg: outputJpeg,
            jpegQuality: outputJpeg ? 0.85 : 1.0
        ) else {
            throw NSError(domain: "steganography", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "INVALID_PNG"])
        }
        return out
    }

    static func extractPng(pngBytes: Data) -> Data? {
        if PngBitmap.isJpegCarrier(pngBytes) {
            SteganographyLog.debug("drm extract: JPEG path \(pngBytes.count)B")
            if let native = JpegCoefNative.extractPayloadDrm(jpegIn: pngBytes) {
                return native
            }
            SteganographyLog.warn("drm extract: native JPEG path failed, trying spatial fallback")
        }

        guard let decoded = PngBitmap.decodePng(pngBytes) else {
            SteganographyLog.warn("drm extract: decode failed")
            return nil
        }
        let pixels = decoded.pixels
        let w = decoded.width
        let h = decoded.height
        if w < 8 || h < 8 { return nil }

        let bw = w / 8
        let bh = h / 8
        let blockCount = bw * bh
        let maxBits = blockCount / repetition
        if maxBits < 64 {
            SteganographyLog.warn("drm extract spatial: too few blocks \(blockCount)")
            return nil
        }

        SteganographyLog.debug("drm extract spatial: \(w)x\(h) blocks=\(blockCount) maxBits=\(maxBits)")

        let y = extractY(pixels: pixels, w: w, h: h)
        var bits = [Int]()
        bits.reserveCapacity(maxBits)

        for bitIdx in 0 ..< maxBits {
            var votesFor1 = 0
            for rep in 0 ..< repetition {
                let blockIdx = bitIdx * repetition + rep
                guard blockIdx < blockCount else { break }
                let bx = blockIdx % bw
                let by = blockIdx / bw
                let block = getYBlock(y: y, w: w, h: h, bx: bx, by: by)
                let f = dct2D(block)
                for (ua, va, ub, vb) in pairs {
                    if f[ua][va] >= f[ub][vb] { votesFor1 += 1 }
                }
            }
            bits.append(votesFor1 * 2 >= repetition * pairs.count ? 1 : 0)
        }

        if bits.count < 64 { return nil }
        let header = bitsToBytes(bits: bits, startBit: 0, byteCount: 8)
        guard header.count == 8,
              header[0] == magic[0], header[1] == magic[1],
              header[2] == magic[2], header[3] == magic[3] else {
            SteganographyLog.warn("drm extract spatial: bad magic \(SteganographyLog.magicLabel(Data(header)))")
            return nil
        }

        let len =
            (Int(header[4]) & 0xFF) << 24 |
            (Int(header[5]) & 0xFF) << 16 |
            (Int(header[6]) & 0xFF) << 8  |
            (Int(header[7]) & 0xFF)
        if len < 0 || 8 + len > 10_000_000 {
            SteganographyLog.warn("drm extract spatial: invalid len=\(len)")
            return nil
        }
        let totalBytes = 8 + len
        if totalBytes * 8 > bits.count {
            SteganographyLog.warn("drm extract spatial: truncated len=\(len)")
            return nil
        }
        SteganographyLog.debug("drm extract spatial ok payloadLen=\(len)")
        return bitsToBytes(bits: bits, startBit: 0, byteCount: totalBytes)
    }

    private static func embedBitInPair(
        _ f: inout [[Double]],
        _ bit: Int,
        _ ua: Int, _ va: Int,
        _ ub: Int, _ vb: Int
    ) {
        let target = bit == 1 ? delta : -delta
        var a = f[ua][va]
        var b = f[ub][vb]
        let adjust = (target - (a - b)) / 2.0
        a += adjust
        b -= adjust
        f[ua][va] = min(lim, max(-lim, a))
        f[ub][vb] = min(lim, max(-lim, b))
    }

    private static func extractY(pixels: [Int32], w: Int, h: Int) -> [Double] {
        var y = [Double](repeating: 0, count: w * h)
        for i in 0 ..< (w * h) {
            let p = Int(pixels[i])
            y[i] = 0.299 * Double((p >> 16) & 0xFF)
                + 0.587 * Double((p >> 8) & 0xFF)
                + 0.114 * Double(p & 0xFF)
        }
        return y
    }

    private static func applyYToRgb(pixels: inout [Int32], y: [Double], w: Int, h: Int) {
        for i in 0 ..< (w * h) {
            let p = Int(pixels[i])
            let r0 = Double((p >> 16) & 0xFF)
            let g0 = Double((p >> 8) & 0xFF)
            let b0 = Double(p & 0xFF)
            let d = y[i] - (0.299 * r0 + 0.587 * g0 + 0.114 * b0)
            let a = p & -16_777_216
            pixels[i] = Int32(a
                | (Int(min(255, max(0, r0 + d))) << 16)
                | (Int(min(255, max(0, g0 + d))) << 8)
                | Int(min(255, max(0, b0 + d))))
        }
    }

    private static func getYBlock(y: [Double], w: Int, h: Int, bx: Int, by: Int) -> [[Double]] {
        var block = Array(repeating: Array(repeating: 0.0, count: 8), count: 8)
        for yy in 0 ..< 8 {
            for xx in 0 ..< 8 {
                let px = bx * 8 + xx; let py = by * 8 + yy
                block[yy][xx] = px < w && py < h ? y[py * w + px] - 128.0 : 0.0
            }
        }
        return block
    }

    private static func putYBlock(
        y: inout [Double], w: Int, h: Int,
        bx: Int, by: Int, spatial: [[Double]]
    ) {
        for yy in 0 ..< 8 {
            for xx in 0 ..< 8 {
                let px = bx * 8 + xx; let py = by * 8 + yy
                if px < w && py < h {
                    y[py * w + px] = min(255, max(0, spatial[yy][xx] + 128.0))
                }
            }
        }
    }

    private static func dct2D(_ block: [[Double]]) -> [[Double]] {
        let n = 8
        var f = Array(repeating: Array(repeating: 0.0, count: n), count: n)
        let pi = Double.pi
        for u in 0 ..< n {
            for v in 0 ..< n {
                var sum = 0.0
                for yy in 0 ..< n {
                    for xx in 0 ..< n {
                        sum += block[yy][xx]
                            * cos(pi * Double(u) * Double(2 * xx + 1) / 16.0)
                            * cos(pi * Double(v) * Double(2 * yy + 1) / 16.0)
                    }
                }
                let cu = u == 0 ? 1.0 / sqrt(2.0) : 1.0
                let cv = v == 0 ? 1.0 / sqrt(2.0) : 1.0
                f[u][v] = 0.25 * cu * cv * sum
            }
        }
        return f
    }

    private static func idct2D(_ f: [[Double]]) -> [[Double]] {
        let n = 8
        var block = Array(repeating: Array(repeating: 0.0, count: n), count: n)
        let pi = Double.pi
        for yy in 0 ..< n {
            for xx in 0 ..< n {
                var sum = 0.0
                for u in 0 ..< n {
                    for v in 0 ..< n {
                        let cu = u == 0 ? 1.0 / sqrt(2.0) : 1.0
                        let cv = v == 0 ? 1.0 / sqrt(2.0) : 1.0
                        sum += cu * cv * f[u][v]
                            * cos(pi * Double(u) * Double(2 * xx + 1) / 16.0)
                            * cos(pi * Double(v) * Double(2 * yy + 1) / 16.0)
                    }
                }
                block[yy][xx] = 0.25 * sum
            }
        }
        return block
    }

    private static func bitsToBytes(bits: [Int], startBit: Int, byteCount: Int) -> Data {
        var out = [UInt8](repeating: 0, count: byteCount)
        for i in 0 ..< byteCount {
            var v = 0
            for j in 0 ... 7 { v = (v << 1) | bits[startBit + i * 8 + j] }
            out[i] = UInt8(truncatingIfNeeded: v)
        }
        return Data(out)
    }
}
