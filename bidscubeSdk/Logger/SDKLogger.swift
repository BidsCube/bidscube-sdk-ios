import Foundation

/// Thin facade over ``Logger`` so demo UI (`SDKLogger.d`) shares the same enable flag.
class SDKLogger {
    static func setLoggingEnabled(_ enabled: Bool) {
        Logger.setLoggingEnabled(enabled)
    }

    static func d(_ tag: String, _ message: String) {
        Logger.info("[\(tag)] \(message)")
    }

    static func i(_ tag: String, _ message: String) {
        Logger.info("[\(tag)] \(message)")
    }

    static func w(_ tag: String, _ message: String) {
        Logger.warning("[\(tag)] \(message)")
    }

    static func e(_ tag: String, _ message: String) {
        Logger.error("[\(tag)] \(message)")
    }

    static func v(_ tag: String, _ message: String) {
        Logger.debug("[\(tag)] \(message)")
    }
}
