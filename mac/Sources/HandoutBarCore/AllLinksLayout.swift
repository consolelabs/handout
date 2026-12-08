import CoreGraphics

/// The All links window's widths, in one place so the window, the table and a test agree. The
/// Kiri table is a fixed-width row: a checkbox, a flexible Link column and six fixed columns,
/// the last holding the hover quick actions (Copy, Open, Refresh, Remove).
public enum AllLinksLayout {
    public static let checkboxWidth: CGFloat = 18
    public static let linkMinWidth: CGFloat = 180
    public static let ownerWidth: CGFloat = 72
    public static let storageWidth: CGFloat = 96
    public static let sizeWidth: CGFloat = 56
    public static let hitsWidth: CGFloat = 44
    public static let expiresWidth: CGFloat = 60
    public static let actionsWidth: CGFloat = 158
    /// Space between two columns of a row.
    public static let columnSpacing: CGFloat = 10
    /// Left and right padding of a table row.
    public static let rowPadding: CGFloat = 12
    /// Left and right padding of the content under the toolbar.
    public static let contentPadding: CGFloat = 18

    static var columnCount: Int { 8 }

    /// The narrowest a table row can be before a column clips.
    public static var minTableWidth: CGFloat {
        checkboxWidth + linkMinWidth + ownerWidth + storageWidth + sizeWidth + hitsWidth + expiresWidth + actionsWidth
            + CGFloat(columnCount - 1) * columnSpacing + 2 * rowPadding
    }

    /// The narrowest window that shows the whole table row.
    public static var minContentWidth: CGFloat { minTableWidth + 2 * contentPadding }

    public static let minWindowWidth: CGFloat = 860
    public static let defaultWindowWidth: CGFloat = 920
    public static let minWindowHeight: CGFloat = 460
    public static let defaultWindowHeight: CGFloat = 600
}
