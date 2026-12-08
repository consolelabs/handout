import Foundation

/// Reads a variable that exists under a handout name and a share name. A set handout name
/// wins, even when empty; the share name is the fallback. Same rule as the CLI's.
public enum EnvNames {
    public static func value(_ name: String, fallback: String, in env: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        env[name] ?? env[fallback]
    }
}
