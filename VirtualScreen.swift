import Foundation
import CoreGraphics

/// Màn hình ảo 1920x1080 để macOS coi như đang có màn hình ngoài.
final class VirtualScreen {
    private var display: CGVirtualDisplay?
    var isOn: Bool { display != nil }
    var displayID: CGDirectDisplayID? { display?.displayID }

    @discardableResult
    func start() -> Bool {
        if display != nil { return true }
        let desc = CGVirtualDisplayDescriptor()
        desc.name = "KeepAwake Virtual Display"
        desc.maxPixelsWide = 1920
        desc.maxPixelsHigh = 1080
        desc.sizeInMillimeters = CGSize(width: 527, height: 296)
        desc.vendorID = 0x4B41
        desc.productID = 0x0001
        desc.serialNum = 1
        desc.queue = DispatchQueue.main
        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = 0
        settings.modes = [CGVirtualDisplayMode(width: 1920, height: 1080, refreshRate: 60)]
        guard let d = CGVirtualDisplay(descriptor: desc), d.apply(settings) else { return false }
        display = d
        return true
    }

    func stop() { display = nil }
}
