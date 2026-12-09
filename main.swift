import Cocoa
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let awake = Awake()
    let stats = Stats()
    let prefs = Prefs()
    let popover = NSPopover()
    var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ n: Notification) {
        if let b = item.button {
            b.target = self
            b.action = #selector(clicked)
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
            b.imagePosition = .imageLeading
        }
        popover.behavior = .transient
        popover.delegate = self
        let hc = NSHostingController(
            rootView: PopoverView(awake: awake, stats: stats, prefs: prefs, quit: { [weak self] in self?.quit() }))
        hc.sizingOptions = [.preferredContentSize]   // popover tự co giãn theo nội dung SwiftUI
        popover.contentViewController = hc
        popover.animates = true
        awake.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { self?.refresh() }
        }.store(in: &bag)
        refresh()
    }

    @objc func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            popover.performClose(nil)
            let m = NSMenu()
            m.addItem(withTitle: awake.active ? "Tắt giữ sáng" : "Bật giữ sáng", action: #selector(toggle), keyEquivalent: "").target = self
            m.addItem(.separator())
            m.addItem(withTitle: "Giữ sáng trong…", action: nil, keyEquivalent: "").isEnabled = false
            for (i, o) in Awake.options.enumerated() {
                let mi = m.addItem(withTitle: o.0, action: #selector(pick(_:)), keyEquivalent: "")
                mi.target = self; mi.tag = i
                if i == awake.selectedIndex { mi.state = .on }
            }
            m.addItem(.separator())
            m.addItem(withTitle: "Thoát", action: #selector(quit), keyEquivalent: "q").target = self
            item.menu = m
            item.button?.performClick(nil)
            item.menu = nil
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let b = item.button {
            awake.refreshLid()
            popover.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            // đợi animation mở xong rồi mới bắt đầu đọc số liệu
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                if self?.popover.isShown == true { self?.stats.startPolling() }
            }
        }
    }

    func popoverDidClose(_ notification: Notification) { stats.stopPolling() }

    @objc func toggle() { awake.toggle() }
    @objc func pick(_ s: NSMenuItem) { awake.selectedIndex = s.tag; awake.start() }

    func refresh() {
        let img = NSImage(systemSymbolName: awake.active ? "sun.max.fill" : "moon.zzz", accessibilityDescription: nil)
        img?.isTemplate = true
        item.button?.image = img
        if awake.active, !awake.remainingText.isEmpty {
            item.button?.attributedTitle = NSAttributedString(string: " " + awake.remainingText,
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)])
        } else {
            item.button?.title = ""
        }
        item.button?.toolTip = "Click để xem thông số hệ thống"
    }

    @objc func quit() {
        popover.performClose(nil)
        awake.shutdown()
        NSApp.terminate(nil)
    }
}

if let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
   let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
    for f in files where f.pathExtension == "ttf" {
        CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
    }
}

if CommandLine.arguments.contains("--vdtest") {
    _ = NSApplication.shared
    func ids() -> [CGDirectDisplayID] {
        var n: UInt32 = 0; var a = [CGDirectDisplayID](repeating: 0, count: 16)
        CGGetOnlineDisplayList(16, &a, &n); return Array(a.prefix(Int(n)))
    }
    print("trước:", ids())
    let vs = VirtualScreen()
    print("start:", vs.start(), "id:", vs.displayID as Any)
    RunLoop.current.run(until: Date().addingTimeInterval(2))
    print("sau:", ids())
    for id in ids() { print(id, CGDisplayPixelsWide(id), "x", CGDisplayPixelsHigh(id), "builtin:", CGDisplayIsBuiltin(id) != 0) }
    vs.stop()
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    print("sau stop:", ids())
    exit(0)
}

if CommandLine.arguments.contains("--dump") {
    let st = Stats()
    _ = st.compute()
    Thread.sleep(forTimeInterval: 1.5)
    print(st.compute(), "tcp:", Stats.countConnections())
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    let st = Stats()
    var snap = st.compute()
    Thread.sleep(forTimeInterval: 1)
    snap = st.compute()
    st.s = snap
    let aw = Awake(); aw.selectedIndex = 2; aw.start()
    let view = PopoverView(awake: aw, stats: st, prefs: Prefs(), quit: {})
    let host = NSHostingView(rootView: view)
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let win = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    win.contentView = host
    win.backgroundColor = .windowBackgroundColor
    host.layoutSubtreeIfNeeded()
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
