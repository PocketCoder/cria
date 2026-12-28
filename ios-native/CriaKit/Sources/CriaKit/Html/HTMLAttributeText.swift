import Foundation

/// Attribute values as the browser reads them, for app code that picks addresses out of sanitised HTML.
public enum HTMLAttributeText {
    /// Resolves character references once: the attribute text `?a=1&amp;b=2` is the address `?a=1&b=2`.
    public static func decode(_ value: String) -> String {
        HTMLEntities.decode(value)
    }
}
