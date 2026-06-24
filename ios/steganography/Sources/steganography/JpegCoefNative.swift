import Foundation

@_silgen_name("jpeg_stego_dct_embed")
private func jpeg_stego_dct_embed(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int,
    _ payload: UnsafePointer<UInt8>?,
    _ payloadLen: Int,
    _ outLen: UnsafeMutablePointer<Int>?
) -> UnsafeMutablePointer<UInt8>?

@_silgen_name("jpeg_stego_dct_extract")
private func jpeg_stego_dct_extract(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int,
    _ maxBytes: Int32,
    _ outLen: UnsafeMutablePointer<Int>?
) -> UnsafeMutablePointer<UInt8>?

@_silgen_name("jpeg_stego_dct_free")
private func jpeg_stego_dct_free(_ ptr: UnsafeMutablePointer<UInt8>?)

@_silgen_name("jpeg_stego_robust2_embed")
private func jpeg_stego_robust2_embed(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int32,
    _ payload: UnsafePointer<UInt8>?,
    _ payloadLen: Int32,
    _ outJpeg: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?,
    _ outLen: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("jpeg_stego_robust2_extract")
private func jpeg_stego_robust2_extract(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int32,
    _ outPayload: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?,
    _ outLen: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("jpeg_stego_robust2_free")
private func jpeg_stego_robust2_free(_ ptr: UnsafeMutableRawPointer?)

@_silgen_name("jpeg_stego_residual_embed")
private func jpeg_stego_residual_embed(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int32,
    _ payload: UnsafePointer<UInt8>?,
    _ payloadLen: Int32,
    _ outJpeg: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?,
    _ outLen: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("jpeg_stego_residual_extract")
private func jpeg_stego_residual_extract(
    _ jpegIn: UnsafePointer<UInt8>?,
    _ jpegLen: Int32,
    _ outPayload: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?,
    _ outLen: UnsafeMutablePointer<Int32>?
) -> Int32

@_silgen_name("jpeg_stego_residual_free")
private func jpeg_stego_residual_free(_ ptr: UnsafeMutableRawPointer?)

enum JpegCoefNative {

    static func embedPayload(jpegIn: Data, payload: Data) -> Data? {
        var outLen: Int = 0
        let result: UnsafeMutablePointer<UInt8>? = jpegIn.withUnsafeBytes { jpegBuf in
            payload.withUnsafeBytes { payloadBuf in
                guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let p = payloadBuf.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return nil }
                return jpeg_stego_dct_embed(j, jpegIn.count, p, payload.count, &outLen)
            }
        }
        guard let ptr = result, outLen > 0 else {
            SteganographyLog.warn("dct embed failed jpegIn=\(jpegIn.count) payload=\(payload.count)")
            return nil
        }
        defer { jpeg_stego_dct_free(ptr) }
        return Data(bytes: ptr, count: outLen)
    }

    static func extractPayload(jpegIn: Data, maxBytes: Int) -> Data? {
        var outLen: Int = 0
        let result: UnsafeMutablePointer<UInt8>? = jpegIn.withUnsafeBytes { jpegBuf in
            guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            return jpeg_stego_dct_extract(j, jpegIn.count, Int32(maxBytes), &outLen)
        }
        guard let ptr = result, outLen > 0 else {
            SteganographyLog.warn("dct extract failed jpegIn=\(jpegIn.count) maxBytes=\(maxBytes) outLen=\(outLen)")
            return nil
        }
        defer { jpeg_stego_dct_free(ptr) }
        return Data(bytes: ptr, count: outLen)
    }

    static func embedPayloadRobust2(jpegIn: Data, payload: Data) -> Data? {
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int32 = 0

        let rc: Int32 = jpegIn.withUnsafeBytes { jpegBuf in
            payload.withUnsafeBytes { payloadBuf in
                guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let p = payloadBuf.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return Int32(-1) }
                return jpeg_stego_robust2_embed(j, Int32(jpegIn.count),
                                                p, Int32(payload.count),
                                                &outPtr, &outLen)
            }
        }

        guard rc == 0, let ptr = outPtr, outLen > 0 else {
            SteganographyLog.warn("robust2 embed rc=\(rc) jpegIn=\(jpegIn.count) payload=\(payload.count)")
            return nil
        }
        defer { jpeg_stego_robust2_free(ptr) }
        return Data(bytes: ptr, count: Int(outLen))
    }

    static func extractPayloadRobust2(jpegIn: Data) -> Data? {
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int32 = 0

        let rc: Int32 = jpegIn.withUnsafeBytes { jpegBuf in
            guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self)
            else { return Int32(-1) }
            return jpeg_stego_robust2_extract(j, Int32(jpegIn.count), &outPtr, &outLen)
        }

        guard rc == 0, let ptr = outPtr, outLen > 0 else {
            SteganographyLog.warn(
                "robust2 extract rc=\(rc) jpegIn=\(jpegIn.count) " +
                robust2ExtractHint(rc)
            )
            return nil
        }
        defer { jpeg_stego_robust2_free(ptr) }
        SteganographyLog.debug("robust2 extract ok outLen=\(outLen) magic=\(SteganographyLog.magicLabel(Data(bytes: ptr, count: min(8, Int(outLen)))))")
        return Data(bytes: ptr, count: Int(outLen))
    }

    static func embedPayloadDrm(jpegIn: Data, payload: Data) -> Data? {
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int32 = 0

        let rc: Int32 = jpegIn.withUnsafeBytes { jpegBuf in
            payload.withUnsafeBytes { payloadBuf in
                guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let p = payloadBuf.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return Int32(-1) }
                return jpeg_stego_residual_embed(
                    j, Int32(jpegIn.count),
                    p, Int32(payload.count),
                    &outPtr, &outLen
                )
            }
        }

        guard rc == 0, let ptr = outPtr, outLen > 0 else {
            SteganographyLog.warn("drm embed rc=\(rc) jpegIn=\(jpegIn.count) payload=\(payload.count)")
            return nil
        }
        defer { jpeg_stego_residual_free(ptr) }
        return Data(bytes: ptr, count: Int(outLen))
    }

    static func extractPayloadDrm(jpegIn: Data) -> Data? {
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int32 = 0

        let rc: Int32 = jpegIn.withUnsafeBytes { jpegBuf in
            guard let j = jpegBuf.baseAddress?.assumingMemoryBound(to: UInt8.self)
            else { return Int32(-1) }
            return jpeg_stego_residual_extract(j, Int32(jpegIn.count), &outPtr, &outLen)
        }

        guard rc == 0, let ptr = outPtr, outLen > 0 else {
            SteganographyLog.warn(
                "drm extract rc=\(rc) jpegIn=\(jpegIn.count) " +
                residualExtractHint(rc)
            )
            return nil
        }
        defer { jpeg_stego_residual_free(ptr) }
        SteganographyLog.debug("drm extract ok outLen=\(outLen) magic=\(SteganographyLog.magicLabel(Data(bytes: ptr, count: min(8, Int(outLen)))))")
        return Data(bytes: ptr, count: Int(outLen))
    }

    private static func robust2ExtractHint(_ rc: Int32) -> String {
        switch rc {
        case -1: return "bad_args"
        case -2: return "read_luma_grid_failed"
        case -3: return "insufficient_carriers"
        case -4: return "hamming_decode_failed"
        case -5: return "alloc_failed"
        default: return "unknown"
        }
    }

    private static func residualExtractHint(_ rc: Int32) -> String {
        switch rc {
        case -1: return "bad_args"
        case -2: return "read_luma_grid_failed"
        case -3: return "too_few_blocks"
        case -5: return "bad_magic"
        case -6: return "bad_length"
        case -7: return "truncated_bits"
        case -8: return "alloc_failed"
        default: return "unknown"
        }
    }
}
