#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import BananaUI

enum TestSupport {
    @MainActor
    static func makeWindow(size: CGSize, root: some View, origin: NSPoint = NSPoint(x: 80, y: 80)) -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(origin: origin, size: size),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: root.frame(width: size.width, height: size.height, alignment: .topLeading))
        window.makeKeyAndOrderFront(nil)
        return window
    }

    @MainActor
    static func click(_ x: CGFloat, _ y: CGFloat, _ down: NSEvent.EventType = .leftMouseDown,
                      control: Bool = false, in window: NSWindow) async throws {
        let view = window.contentView!
        let point = view.convert(NSPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y), to: nil)
        for type in [down, down == .leftMouseDown ? .leftMouseUp : .rightMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: control ? .control : [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            if !SecondaryClickRouter.shared.route(event, in: window) { window.sendEvent(event) }
        }
        try await settle()
    }

    @MainActor
    static func settle(_ milliseconds: Int = 300) async throws {
        try await Task.sleep(for: .milliseconds(milliseconds))
    }

    @MainActor
    static func extraVisibleWindows(besides host: NSWindow) -> [NSWindow] {
        NSApp.windows.filter { $0 !== host && $0.isVisible && $0.alphaValue > 0 }
    }

    @MainActor
    static func sendClick(_ x: CGFloat, _ y: CGFloat, in window: NSWindow) async throws {
        let view = window.contentView!
        let point = view.convert(NSPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            window.sendEvent(event)
        }
        try await settle()
    }

    @MainActor
    static func findView<T: NSView>(_ type: T.Type, in root: NSView?) -> T? {
        guard let root else { return nil }
        if let match = root as? T { return match }
        for child in root.subviews {
            if let match = findView(type, in: child) { return match }
        }
        return nil
    }

    @MainActor
    static func pump(_ seconds: TimeInterval = 0.3) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    static func scrollEvent(deltaX: CGFloat, deltaY: CGFloat = 0, phase: Int64, momentum: Int64 = 0) -> NSEvent? {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let cg = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
                               wheel1: Int32(deltaY), wheel2: Int32(deltaX), wheel3: 0) else { return nil }
        cg.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        cg.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        return NSEvent(cgEvent: cg)
    }

    /// Quartz global coordinates, origin at the top-left of the main display.
    static func warpMouse(to quartz: CGPoint) {
        CGWarpMouseCursorPosition(quartz)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    static func quartzPoint(forAppKit point: NSPoint) -> CGPoint {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return CGPoint(x: point.x, y: height - point.y)
    }
}

@MainActor
final class HostEnabledFlag: ObservableObject {
    @Published var enabled = true
}

struct EnabledHost<Content: View>: View {
    @ObservedObject var flag: HostEnabledFlag
    var onOpen: () -> Void
    let content: Content

    init(flag: HostEnabledFlag, onOpen: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.flag = flag
        self.onOpen = onOpen
        self.content = content()
    }

    var body: some View {
        content.bananaContextMenuHost(enabled: flag.enabled, onOpen: onOpen)
    }
}
#endif
