#if os(macOS)
import SwiftUI
import AppKit

/// Create a macOS Panel window
/// Since NSPanel is AppKit only, we set the panel content to be an NSHostingView with the SwiftUI content passed to it.

@MainActor
public final class FloatingPanel<Content: View>: NSPanel, NSWindowDelegate {
    let panelID: String
    let defaultSize: CGSize
    let style: FloatingPanelStyle
    let allowMove: Bool
    let allowResize: Bool
    let autoSizeToContent: Bool
    @Binding var sourceViewFrameInScreen: CGRect?
    @Binding var presentationAnchorInSourceView: CGPoint?
    var lastPresentationAnchor: CGPoint?
    var hasPersistedFrame = false
    var isAnimatingPresentation = false
    var isAnimatingClose = false
    var onPanelClose: (() -> Void)?

    public init(
        id: String,
        defaultSize: CGSize = CGSize(width: 360, height: 320),
        style: FloatingPanelStyle = .default,
        allowMove: Bool = true,
        allowResize: Bool = true,
        autoSizeToContent: Bool = false,
        sourceViewFrameInScreen: Binding<CGRect?> = .constant(nil),
        presentationAnchorInSourceView: Binding<CGPoint?> = .constant(nil),
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.panelID = id
        self.defaultSize = defaultSize
        self.style = style
        self.allowMove = allowMove
        self.allowResize = allowResize
        self.autoSizeToContent = autoSizeToContent
        self._sourceViewFrameInScreen = sourceViewFrameInScreen
        self._presentationAnchorInSourceView = presentationAnchorInSourceView
        self.onPanelClose = onClose

        var styleMask: NSWindow.StyleMask = [.nonactivatingPanel, .titled, .fullSizeContentView]
        if allowResize {
            styleMask.insert(.resizable)
        }

        super.init(
            contentRect: CGRect(origin: .zero, size: defaultSize),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )

        hasPersistedFrame = setFrameUsingName(id)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.transient, .moveToActiveSpace]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = allowMove
        isMovable = allowMove
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        backgroundColor = .windowBackgroundColor
        hasShadow = true
        minSize = CGSize(width: 220, height: 140)

        let rootView = content()
            .ignoresSafeArea(SafeAreaRegions.all)

        if autoSizeToContent {
            contentView = NSHostingView(
                rootView: AnyView(
                    FloatingPanelContentSizer<AnyView>(
                        content: { AnyView(rootView) },
                        onSizeChange: { [weak self] in
                            self?.resizeToFitContent()
                        }
                    )
                )
            )
        } else {
            contentView = NSHostingView(rootView: rootView)
        }

        delegate = self
    }

    public var isPresented: Bool {
        isVisible
    }

    public override func close() {
        dismiss()
    }

    public func updateOnClose(_ onClose: (() -> Void)?) {
        onPanelClose = onClose
    }

    var resolvedSourceAnchorInScreen: CGPoint? {
        guard let frame = sourceViewFrameInScreen, let anchor = presentationAnchorInSourceView else {
            return nil
        }
        return CGPoint(x: frame.minX + anchor.x, y: frame.minY + anchor.y)
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { true }

    public func windowDidMove(_ notification: Notification) {
        persistFrameIfAppropriate()
    }

    public func windowDidResize(_ notification: Notification) {
        persistFrameIfAppropriate()
    }

    public func windowDidEndLiveResize(_ notification: Notification) {
        persistFrameIfAppropriate()
    }

    public func windowDidResignKey(_ notification: Notification) {
        dismiss()
    }

    public func windowDidResignMain(_ notification: Notification) {
        // Non-activating panels can resign main during normal interactions.
        // Only key-resign should trigger dismissal.
    }
}
#endif
