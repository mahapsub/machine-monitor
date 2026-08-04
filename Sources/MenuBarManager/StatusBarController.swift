import AppKit
import Combine

@MainActor
final class StatusBarController: NSObject, ObservableObject {
    @Published private(set) var isCollapsed = false

    private let toggleItem: NSStatusItem
    private let separatorItem: NSStatusItem
    private let expandedLength: CGFloat = 18

    var onSettingsRequested: (() -> Void)?

    var button: NSStatusBarButton? {
        toggleItem.button
    }

    override init() {
        // New status items are inserted to the left of existing status items.
        // Creating the handle first makes the layout, from right to left:
        // handle, separator, items the user chooses to hide.
        toggleItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        separatorItem = NSStatusBar.system.statusItem(withLength: 18)
        super.init()

        configureToggleItem()
        configureSeparatorItem()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func showHiddenItems() {
        setCollapsed(false)
    }

    func hideSelectedItems() {
        setCollapsed(true)
    }

    func toggleHiddenItems() {
        setCollapsed(!isCollapsed)
    }

    private func configureToggleItem() {
        guard let button = toggleItem.button else {
            return
        }

        button.target = self
        button.action = #selector(toggleButtonClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateToggleButton()
    }

    private func configureSeparatorItem() {
        separatorItem.button?.toolTip = "Items to the left are managed by Menu Bar Manager"
        updateSeparatorButton()
    }

    private func setCollapsed(_ collapsed: Bool) {
        isCollapsed = collapsed
        separatorItem.length = collapsed ? collapsedLength() : expandedLength
        updateSeparatorButton()
        updateToggleButton()
    }

    private func collapsedLength() -> CGFloat {
        let widestScreen = NSScreen.screens.map { $0.frame.width }.max() ?? 3_000
        return max(500, min(widestScreen * 2, 10_000))
    }

    private func updateToggleButton() {
        let symbolName = isCollapsed
            ? "chevron.left"
            : "chevron.right"

        toggleItem.button?.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: isCollapsed
                ? "Show hidden menu-bar items"
                : "Hide selected menu-bar items"
        )
        toggleItem.button?.image?.isTemplate = true
        toggleItem.button?.toolTip = isCollapsed
            ? "Show hidden menu-bar items"
            : "Hide selected menu-bar items"
    }

    private func updateSeparatorButton() {
        separatorItem.button?.image = isCollapsed
            ? nil
            : NSImage(
                systemSymbolName: "circle.fill",
                accessibilityDescription: "Managed menu-bar zone"
            )
        separatorItem.button?.image?.isTemplate = true
    }

    @objc private func toggleButtonClicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        let isSecondaryClick = event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.control) == true

        if isSecondaryClick {
            onSettingsRequested?()
        } else {
            toggleHiddenItems()
        }
    }

    @objc private func screenParametersChanged() {
        guard isCollapsed else {
            return
        }

        separatorItem.length = collapsedLength()
    }
}
