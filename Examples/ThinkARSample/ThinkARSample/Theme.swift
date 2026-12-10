import SwiftUI

/// Every spacing, size and colour the sample sets, in one place. The rest is
/// the system's own styling.
enum Theme {
    enum Spacing {
        static let small: CGFloat = 4
        static let medium: CGFloat = 8
    }

    enum Size {
        static let photoMaxHeight: CGFloat = 320
        /// The glass camera's picture shape.
        static let videoAspect: CGFloat = 16.0 / 9.0
    }

    /// Log lines: small and fixed-width, so columns line up.
    static let logFont = Font.caption.monospaced()
    static let cornerRadius: CGFloat = 6
    static let error = Color.red
    static let good = Color.green
    static let busy = Color.orange
}
