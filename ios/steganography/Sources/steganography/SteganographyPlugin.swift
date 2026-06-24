import Flutter
import UIKit

public class SteganographyPlugin: NSObject, FlutterPlugin {
    private let bgQueue = DispatchQueue(label: "com.example.steganography.bg", qos: .userInitiated)

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "steganography", binaryMessenger: registrar.messenger())
        let instance = SteganographyPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "embedPng":
            guard let args = call.arguments as? [String: Any],
                  let png = Self.data(from: args["png"]),
                  let payload = Self.data(from: args["payload"]) else {
                result(FlutterError(code: "INVALID_ARGS", message: "png and payload required", details: nil))
                return
            }
            let method = (args["method"] as? Int) ?? 0
            bgQueue.async {
                do {
                    let out: Data
                    switch method {
                    case 0:
                        out = try LsbSteganography.embedPng(pngBytes: png, data: payload)
                    case 1:
                        out = try DctSteganography.embedPng(pngBytes: png, data: payload)
                    case 2:
                        out = try TelegramRobust2Steganography.embedPng(pngBytes: png, data: payload)
                    case 3:
                        out = try DctResidualModulationSteganography.embedPng(pngBytes: png, data: payload)
                    default:
                        DispatchQueue.main.async {
                            result(FlutterError(code: "BAD_METHOD", message: "method must be 0–3", details: nil))
                        }
                        return
                    }
                    DispatchQueue.main.async {
                        result(FlutterStandardTypedData(bytes: out))
                    }
                } catch let e as NSError {
                    let code = e.userInfo[NSLocalizedDescriptionKey] as? String ?? "ERROR"
                    DispatchQueue.main.async {
                        result(FlutterError(code: code, message: code, details: nil))
                    }
                }
            }
        case "extractPng":
            guard let args = call.arguments as? [String: Any],
                  let png = Self.data(from: args["png"]) else {
                result(FlutterError(code: "INVALID_ARGS", message: "png required", details: nil))
                return
            }
            let method = (args["method"] as? Int) ?? 0
            bgQueue.async {
                SteganographyLog.debug(
                    "extractPng start method=\(SteganographyLog.methodName(method)) " +
                    "bytes=\(png.count) carrier=\(SteganographyLog.carrierKind(png)) " +
                    "head=\(SteganographyLog.hexPrefix(png))"
                )
                let extracted: Data?
                switch method {
                case 0:
                    extracted = LsbSteganography.extractPng(pngBytes: png)
                case 1:
                    extracted = DctSteganography.extractPng(pngBytes: png)
                case 2:
                    extracted = TelegramRobust2Steganography.extractPng(pngBytes: png)
                case 3:
                    extracted = DctResidualModulationSteganography.extractPng(pngBytes: png)
                default:
                    DispatchQueue.main.async {
                        result(FlutterError(code: "BAD_METHOD", message: "method must be 0–3", details: nil))
                    }
                    return
                }
                if let data = extracted {
                    SteganographyLog.debug(
                        "extractPng ok method=\(SteganographyLog.methodName(method)) " +
                        "packed=\(data.count)B magic=\(SteganographyLog.magicLabel(data)) " +
                        "head=\(SteganographyLog.hexPrefix(data))"
                    )
                } else {
                    SteganographyLog.warn(
                        "extractPng nil method=\(SteganographyLog.methodName(method)) " +
                        "(native layer found no payload — Dart unpack/decrypt will not run)"
                    )
                }
                DispatchQueue.main.async {
                    if let data = extracted {
                        result(FlutterStandardTypedData(bytes: data))
                    } else {
                        result(nil)
                    }
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func data(from value: Any?) -> Data? {
        if let d = value as? FlutterStandardTypedData {
            return d.data
        }
        if let d = value as? Data {
            return d
        }
        return nil
    }
}
