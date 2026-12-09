import Foundation

final class Prefs: ObservableObject {
    static let items: [(key: String, title: String)] = [
        ("cpu", "CPU"), ("gpu", "GPU"), ("ram", "RAM"), ("disk", "Ổ cứng"),
        ("temp", "Nhiệt độ"), ("net", "Mạng (tải lên/xuống)"), ("tcp", "Kết nối TCP"), ("battery", "Pin")
    ]
    @Published var editing = false
    private var hidden: Set<String> {
        didSet { UserDefaults.standard.set(Array(hidden), forKey: "hiddenStats") }
    }
    init() {
        hidden = Set(UserDefaults.standard.stringArray(forKey: "hiddenStats") ?? [])
    }
    func isOn(_ k: String) -> Bool { !hidden.contains(k) }
    func set(_ k: String, _ on: Bool) {
        objectWillChange.send()
        if on { hidden.remove(k) } else { hidden.insert(k) }
    }
}
