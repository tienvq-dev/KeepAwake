import Foundation
import Darwin
import IOKit
import IOKit.ps

struct Snapshot {
    var cpu = 0.0
    var gpu: Double? = nil
    var memUsed = 0.0, memTotal = 0.0
    var diskUsed = 0.0, diskTotal = 0.0
    var temp: Double? = nil
    var thermal = "Bình thường"
    var netDown = 0.0, netUp = 0.0   // bytes/s
    var conns = 0
    var battery: Int? = nil
    var charging = false
}

final class Stats: ObservableObject {
    @Published var s = Snapshot()
    private var timer: Timer?
    private var prevTicks: [UInt32]?
    private var prevNet: (UInt64, UInt64, Date)?
    private var tick = 0
    private var conns = 0
    private let q = DispatchQueue(label: "stats.conns")
    private let work = DispatchQueue(label: "stats.work", qos: .utility)
    private let lock = NSLock()

    func startPolling() {
        stopPolling()
        sample()
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.sample() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    func stopPolling() {
        timer?.invalidate(); timer = nil
        work.async { [weak self] in self?.prevTicks = nil; self?.prevNet = nil; self?.tick = 0 }
    }

    /// Đọc số liệu ở luồng nền, chỉ publish kết quả ở luồng chính.
    func sample() {
        work.async { [weak self] in
            guard let self = self else { return }
            let n = self.compute()
            DispatchQueue.main.async { self.s = n }
        }
    }

    func compute() -> Snapshot {
        var n = Snapshot()
        n.cpu = readCPU()
        n.gpu = readGPU()
        (n.memUsed, n.memTotal) = readMem()
        (n.diskUsed, n.diskTotal) = readDisk()
        let t = read_cpu_temp()
        n.temp = t > 0 ? t : nil
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: n.thermal = "Bình thường"
        case .fair: n.thermal = "Hơi nóng"
        case .serious: n.thermal = "Nóng"
        case .critical: n.thermal = "Quá nóng"
        @unknown default: break
        }
        (n.netDown, n.netUp) = readNet()
        if tick % 3 == 0 {
            q.async { [weak self] in
                let c = Stats.countConnections()
                self?.lock.lock(); self?.conns = c; self?.lock.unlock()
            }
        }
        tick += 1
        lock.lock(); n.conns = conns; lock.unlock()
        (n.battery, n.charging) = readBattery()
        return n
    }

    private func readCPU() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let cur = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3]
        defer { prevTicks = cur }
        guard let p = prevTicks else { return 0 }
        let d = zip(cur, p).map { Double($0 &- $1) }
        let total = d.reduce(0, +)
        return total > 0 ? (total - d[2]) / total * 100 : 0   // 2 = idle
    }

    private func readGPU() -> Double? {
        var it: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &it) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(it) }
        var best: Double? = nil
        var e = IOIteratorNext(it)
        while e != 0 {
            var props: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(e, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let d = props?.takeRetainedValue() as? [String: Any],
               let perf = d["PerformanceStatistics"] as? [String: Any],
               let u = (perf["Device Utilization %"] as? NSNumber)?.doubleValue {
                best = max(best ?? 0, u)
            }
            IOObjectRelease(e)
            e = IOIteratorNext(it)
        }
        return best
    }

    private func readMem() -> (Double, Double) {
        var st = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &st) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        guard r == KERN_SUCCESS else { return (0, total) }
        let page = Double(vm_kernel_page_size)
        let used = Double(st.active_count + st.wire_count + st.compressor_page_count) * page
        return (used, total)
    }

    private func readDisk() -> (Double, Double) {
        let u = URL(fileURLWithPath: "/")
        guard let v = try? u.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
              let total = v.volumeTotalCapacity, let free = v.volumeAvailableCapacityForImportantUsage else { return (0, 0) }
        return (Double(total) - Double(free), Double(total))
    }

    private func readNet() -> (Double, Double) {
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return (0, 0) }
        defer { freeifaddrs(ifap) }
        var rx: UInt64 = 0, tx: UInt64 = 0
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let c = p {
            let name = String(cString: c.pointee.ifa_name)
            if let a = c.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_LINK), name.hasPrefix("en"),
               let data = c.pointee.ifa_data {
                let d = data.assumingMemoryBound(to: if_data.self).pointee
                rx += UInt64(d.ifi_ibytes); tx += UInt64(d.ifi_obytes)
            }
            p = c.pointee.ifa_next
        }
        let now = Date()
        defer { prevNet = (rx, tx, now) }
        guard let pn = prevNet else { return (0, 0) }
        let dt = now.timeIntervalSince(pn.2)
        guard dt > 0 else { return (0, 0) }
        func delta(_ a: UInt64, _ b: UInt64) -> Double { a >= b ? Double(a - b) : Double(a + (1 << 32) - b) }
        return (delta(rx, pn.0) / dt, delta(tx, pn.1) / dt)
    }

    private func readBattery() -> (Int?, Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return (nil, false) }
        for ps in list {
            if let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
               let cap = d[kIOPSCurrentCapacityKey] as? Int {
                let charging = (d[kIOPSIsChargingKey] as? Bool) ?? false
                return (cap, charging)
            }
        }
        return (nil, false)
    }

    static func countConnections() -> Int {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "/usr/sbin/netstat -an | /usr/bin/grep -c '^tcp.*ESTABLISHED'"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return 0 }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return Int(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }
}
