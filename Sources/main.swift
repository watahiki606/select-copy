import AppKit
import Carbon
import ServiceManagement

/// What the focused element holds right now.
enum Selection { case text(String), secure, none }

/// One left-click from mouse-down to mouse-up.
struct ClickGesture {
    let down: CGPoint, up: CGPoint, clickCount: Int, shift: Bool

    /// true only for gestures that create a selection: drag farther than 4 pt, double/triple click, or shift-click.
    var selectsText: Bool {
        hypot(up.x - down.x, up.y - down.y) > 4 || clickCount >= 2 || shift
    }
}

private var enhancedPids = Set<pid_t>()

private func copyAttribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

private func selectedString(of element: AXUIElement) -> String? {
    if let text = copyAttribute(element, kAXSelectedTextAttribute) as? String { return text }
    guard let range = copyAttribute(element, "AXSelectedTextMarkerRange") else { return nil }
    var value: CFTypeRef?
    let result = AXUIElementCopyParameterizedAttributeValue(element, "AXStringForTextMarkerRange" as CFString, range, &value)
    return result == .success ? value as? String : nil
}

func readSelection(of app: NSRunningApplication) -> Selection {
    let pid = app.processIdentifier
    let appElement = AXUIElementCreateApplication(pid)
    var focused = copyAttribute(appElement, kAXFocusedUIElementAttribute)
    if focused == nil, enhancedPids.insert(pid).inserted {
        _ = AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        Thread.sleep(forTimeInterval: 0.3)
        focused = copyAttribute(appElement, kAXFocusedUIElementAttribute)
    }
    guard let focused else { return .none }
    let element = focused as! AXUIElement
    let role = copyAttribute(element, kAXRoleAttribute) as? String
    let subrole = copyAttribute(element, kAXSubroleAttribute) as? String
    if role == "AXSecureTextField" || subrole == kAXSecureTextFieldSubrole as String || IsSecureEventInputEnabled() {
        return .secure
    }
    guard let text = selectedString(of: element),
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .none }
    return .text(text)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var mouseDownLocation = NSEvent.mouseLocation
    private var trusted = false

    private var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "enabled") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        statusItem.menu = NSMenu()
        statusItem.menu?.delegate = self
        updateIcon()
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.mouseDownLocation = NSEvent.mouseLocation
        }
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            guard let self else { return }
            let gesture = ClickGesture(down: mouseDownLocation, up: NSEvent.mouseLocation,
                                       clickCount: event.clickCount, shift: event.modifierFlags.contains(.shift))
            handle(gesture)
        }
    }

    private func handle(_ gesture: ClickGesture) {
        guard enabled, trusted, gesture.selectsText else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard let app = NSWorkspace.shared.frontmostApplication,
                  app.processIdentifier != getpid(),
                  case .text(let text) = readSelection(of: app) else { return }
            let pasteboard = NSPasteboard.general
            guard pasteboard.string(forType: .string) != text else { return }
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        }
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "SelectCopy")
        button.alphaValue = enabled ? 1 : 0.4
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        trusted = AXIsProcessTrusted()
        menu.removeAllItems()
        add(to: menu, "選択したらコピー", #selector(toggleEnabled), checked: enabled)
        add(to: menu, "ログイン時に起動", #selector(toggleLoginItem), checked: SMAppService.mainApp.status == .enabled)
        if !trusted { add(to: menu, "アクセシビリティを許可する…", #selector(openAccessibilitySettings)) }
        menu.addItem(.separator())
        add(to: menu, "SelectCopy を終了", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp)
    }

    private func add(to menu: NSMenu, _ title: String, _ action: Selector, checked: Bool = false, key: String = "", target: AnyObject? = nil) {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = target ?? self
        item.state = checked ? .on : .off
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        updateIcon()
    }

    @objc private func toggleLoginItem() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "ログイン時の起動を変更できませんでした"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
