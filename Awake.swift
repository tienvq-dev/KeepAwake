import Foundation
import IOKit.pwr_mgt

final class Awake: ObservableObject {
    static let options: [(String, TimeInterval?)] = [
        ("Vô hạn", nil), ("15 phút", 15*60), ("30 phút", 30*60),
        ("1 giờ", 3600), ("2 giờ", 7200), ("4 giờ", 4*3600), ("8 giờ", 8*3600)
    ]
    @Published var active = false
    @Published var selectedIndex = 0
    @Published var remainingText = ""   // rỗng nếu vô hạn
    @Published var virtualOn = false
    @Published var virtualError = false
    private let virtualScreen = VirtualScreen()
    @Published var lidOn = false        // pmset disablesleep đang bật
    @Published var lidBusy = false

    init() { refreshLid() }

    // MARK: pmset disablesleep (cần quyền admin)
    static func readLidState() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = ["-g"]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        return text.range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil
    }

    /// Chạy pmset với quyền admin (hiện hộp thoại nhập mật khẩu / Touch ID). Trả về true nếu chạy xong.
    @discardableResult
    static func runPmset(_ on: Bool) -> Bool {
        let script = "do shell script \"/usr/bin/pmset -a disablesleep \(on ? 1 : 0)\" with administrator privileges with prompt \"KeepAwake cần quyền admin để \(on ? "tắt" : "bật lại") chế độ ngủ khi gập máy.\""
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script]
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    func refreshLid() {
        DispatchQueue.global().async {
            let v = Awake.readLidState()
            DispatchQueue.main.async { self.lidOn = v }
        }
    }

    func setLid(_ on: Bool) {
        guard !lidBusy else { return }
        lidBusy = true
        DispatchQueue.global().async {
            Awake.runPmset(on)
            let v = Awake.readLidState()
            DispatchQueue.main.async {
                self.lidBusy = false
                self.lidOn = v
                if v && !self.active { self.start() }
            }
        }
    }

    func toggleLid() { setLid(!lidOn) }

    /// Gọi khi thoát app: trả lại cài đặt ngủ bình thường (đồng bộ, có hộp thoại mật khẩu).
    func shutdown() {
        virtualScreen.stop()
        timer?.invalidate()
        if active { IOPMAssertionRelease(assertionID); active = false }
        if lidOn || Awake.readLidState() { Awake.runPmset(false) }
    }
    private var assertionID: IOPMAssertionID = 0
    private var endDate: Date?
    private var timer: Timer?

    func start() {
        if active { release() }
        let r = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Keep Awake app" as CFString, &assertionID)
        guard r == kIOReturnSuccess else { return }
        active = true
        endDate = Awake.options[selectedIndex].1.map { Date().addingTimeInterval($0) }
        timer?.invalidate()
        if endDate != nil {
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        updateText()
    }

    /// Bật/tắt màn hình ảo. Bật thì tự bật luôn chế độ giữ sáng.
    func toggleVirtual() {
        if virtualScreen.isOn {
            virtualScreen.stop(); virtualOn = false; virtualError = false
        } else if virtualScreen.start() {
            virtualOn = true; virtualError = false
            if !active { start() }
        } else {
            virtualError = true
        }
    }

    func stop() {
        virtualScreen.stop(); virtualOn = false
        if lidOn { setLid(false) }   // hết giờ / tắt giữ sáng thì cũng trả lại ngủ khi gập
        release()
        active = false
        endDate = nil
        timer?.invalidate(); timer = nil
        remainingText = ""
    }

    func toggle() { active ? stop() : start() }

    func select(_ i: Int) {
        selectedIndex = i
        if active { start() }
    }

    private func release() { if active { IOPMAssertionRelease(assertionID) } }

    private func tick() {
        guard let e = endDate else { return }
        if e.timeIntervalSinceNow <= 0 { stop() } else { updateText() }
    }

    private func updateText() {
        guard let e = endDate else { remainingText = ""; return }
        let s = max(0, Int(e.timeIntervalSinceNow.rounded(.up)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        remainingText = h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}
