import SwiftUI

/// Font FZ Poppins (nhúng trong app). Nếu thiếu font thì SwiftUI tự dùng font hệ thống.
func fz(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    let n: String
    switch weight {
    case .bold, .heavy, .black: n = "Bold"
    case .semibold: n = "SemiBold"
    case .medium: n = "Medium"
    default: n = "Regular"
    }
    return .custom("FzPoppins-" + n, size: size)
}

func levelColor(_ f: Double) -> Color {
    f < 0.6 ? .green : (f < 0.85 ? .orange : .red)
}

func fmtBytes(_ b: Double) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(b), countStyle: .binary)
}

func fmtSpeed(_ b: Double) -> String {
    if b < 1024 { return "0 KB/s" }
    let kb = b / 1024
    if kb < 1000 { return String(format: "%.0f KB/s", kb) }
    return String(format: "%.1f MB/s", kb / 1024)
}

struct GaugeTile: View {
    let title: String, detail: String
    let fraction: Double?
    var body: some View {
        let f = min(max(fraction ?? 0, 0), 1)
        VStack(spacing: 4) {
            ZStack {
                Circle().inset(by: 2.5).stroke(Color.primary.opacity(0.1), lineWidth: 5)
                Circle().inset(by: 2.5).trim(from: 0, to: f)
                    .stroke(levelColor(f), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.8), value: f)
                Text(fraction == nil ? "–" : String(format: "%.0f%%", f * 100))
                    .font(fz(12, .semibold)).monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.5), value: f)
                    .lineLimit(1).fixedSize()
                    .offset(y: 0.5)
            }
            .frame(width: 46, height: 46)
            VStack(spacing: 1) {
                Text(title).font(fz(12, .medium))
                Text(detail).font(fz(10)).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
    }
}

struct InfoRow: View {
    let icon: String, title: String, value: String
    var tint: Color = .secondary
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).frame(width: 18).foregroundStyle(tint)
            Text(title)
            Spacer()
            Text(value).monospacedDigit().foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.5), value: value)
        }
        .font(fz(12.5))
    }
}

struct PopoverView: View {
    @ObservedObject var awake: Awake
    @ObservedObject var stats: Stats
    @ObservedObject var prefs: Prefs
    var quit: () -> Void

    var body: some View {
        let s = stats.s
        let tempF = (s.temp ?? 0) / 100
        let tiles: [(String, String, String, Double?)] = [
            ("cpu", "CPU", "\(ProcessInfo.processInfo.activeProcessorCount) lõi", s.cpu / 100),
            ("gpu", "GPU", "Đồ họa", s.gpu.map { $0 / 100 }),
            ("ram", "RAM", fmtBytes(s.memUsed) + " / " + fmtBytes(s.memTotal), s.memTotal > 0 ? s.memUsed / s.memTotal : 0),
            ("disk", "Ổ cứng", fmtBytes(s.diskUsed) + " / " + fmtBytes(s.diskTotal), s.diskTotal > 0 ? s.diskUsed / s.diskTotal : 0)
        ].filter { prefs.isOn($0.0) }
        let rows = stride(from: 0, to: tiles.count, by: 2).map { Array(tiles[$0..<min($0 + 2, tiles.count)]) }

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: awake.active ? "sun.max.fill" : "moon.zzz")
                    .font(fz(16))
                    .foregroundStyle(awake.active ? .orange : .secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Giữ màn hình sáng").font(fz(13, .semibold))
                    Text(awake.active
                         ? (awake.remainingText.isEmpty ? "Đang bật · vô hạn" : "Còn lại " + awake.remainingText)
                         : "Đang tắt")
                        .font(fz(11)).monospacedDigit().foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { awake.active }, set: { _ in awake.toggle() }))
                    .toggleStyle(.switch).labelsHidden()
            }
            HStack {
                Text("Tự tắt sau").font(fz(12.5))
                Spacer()
                Picker("", selection: Binding(get: { awake.selectedIndex }, set: { awake.select($0) })) {
                    ForEach(Array(Awake.options.enumerated()), id: \.offset) { Text($1.0).tag($0) }
                }
                .labelsHidden().frame(width: 110)
            }

            HStack(spacing: 8) {
                Image(systemName: "rectangle.on.rectangle").frame(width: 20)
                    .foregroundStyle(awake.virtualOn ? .blue : .secondary)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Màn hình ảo").font(fz(12.5, .medium))
                    Text(awake.virtualError ? "Không tạo được màn hình ảo" : "Gập máy vẫn chạy · cần cắm sạc")
                        .font(fz(10)).foregroundStyle(awake.virtualError ? .red : .secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { awake.virtualOn }, set: { _ in awake.toggleVirtual() }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
            }

            HStack(spacing: 8) {
                Image(systemName: "laptopcomputer").frame(width: 20)
                    .foregroundStyle(awake.lidOn ? .red : .secondary)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Không ngủ khi gập máy").font(fz(12.5, .medium))
                    Text(awake.lidOn ? "Đang bật · nhớ tắt khi bỏ vào balo" : "Cần quyền admin")
                        .font(fz(10)).foregroundStyle(awake.lidOn ? .red : .secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { awake.lidOn }, set: { _ in awake.toggleLid() }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .disabled(awake.lidBusy)
            }

            Divider()

            if prefs.editing {
                Text("Hiển thị thông số").font(fz(11)).foregroundStyle(.secondary)
                ForEach(Prefs.items, id: \.key) { it in
                    Toggle(it.title, isOn: Binding(get: { prefs.isOn(it.key) }, set: { prefs.set(it.key, $0) }))
                        .toggleStyle(.switch).controlSize(.small)
                        .font(fz(12.5))
                }
            } else {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 6) {
                        ForEach(row, id: \.0) { GaugeTile(title: $0.1, detail: $0.2, fraction: $0.3) }
                        if row.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
                VStack(spacing: 6) {
                    if prefs.isOn("temp") {
                        InfoRow(icon: "thermometer.medium", title: "Nhiệt độ",
                                value: (s.temp.map { String(format: "%.0f°C", $0) } ?? "N/A") + " · " + s.thermal,
                                tint: s.temp == nil ? .secondary : levelColor(tempF))
                    }
                    if prefs.isOn("net") {
                        InfoRow(icon: "arrow.down", title: "Tải xuống", value: fmtSpeed(s.netDown), tint: .blue)
                        InfoRow(icon: "arrow.up", title: "Tải lên", value: fmtSpeed(s.netUp), tint: .pink)
                    }
                    if prefs.isOn("tcp") {
                        InfoRow(icon: "network", title: "Kết nối TCP", value: "\(s.conns)")
                    }
                    if prefs.isOn("battery") {
                        InfoRow(icon: s.charging ? "battery.100.bolt" : "battery.75", title: "Pin",
                                value: s.battery.map { "\($0)%" + (s.charging ? " · đang sạc" : "") } ?? "N/A",
                                tint: s.charging ? .green : .secondary)
                    }
                }
            }

            Divider()
            HStack {
                Button { prefs.editing.toggle() } label: {
                    Image(systemName: prefs.editing ? "checkmark" : "gearshape")
                }
                .buttonStyle(.borderless)
                .help(prefs.editing ? "Xong" : "Chọn thông số hiển thị")
                Spacer()
                Button("Thoát", action: quit).keyboardShortcut("q")
            }
        }
        .font(fz(12.5))
        .padding(10)
        .frame(width: 280)
    }
}
