import AppKit
import IOKit.ps

/// Watches the Mac for what Barry reacts to: whether you are at it, how
/// busy it is, its battery, switching apps and starting to type. Memory
/// pressure, the battery and app switches are pushed by macOS; idle time,
/// typing and CPU load have no push, so `sample` reads them. `onChange` is
/// called when a pushed value changes the state.
@MainActor
final class Mac {
    var onChange: () -> Void = {}
    var onAppSwitch: () -> Void = {}
    private var keysIdle: TimeInterval = 0
    private(set) var state = MacState()
    private var memoryPressed = false
    private var cpuBusyInARow = 0
    private var lastTicks: (busy: UInt64, total: UInt64)?
    private let host = mach_host_self()
    private var pressure: DispatchSourceMemoryPressure?

    init() {
        watchMemory()
        watchBattery()
        readBattery()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onAppSwitch() }
        }
    }

    /// Reads idle time, typing and CPU load; call it now and then. Returns
    /// whether you started typing after a pause since the last call.
    @discardableResult
    func sample() -> Bool {
        // Reading how long since the last input, or the last key, needs no
        // permission: only when, never which key.
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        state.away = idle >= 5 * 60
        let keys = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let typingResumed = keysIdle >= 2 * 60 && keys < keysIdle && keys < 30
        keysIdle = keys
        if let load = cpuLoad() {
            cpuBusyInARow = load > 0.7 ? cpuBusyInARow + 1 : 0
        }
        // Two samples in a row, so a short spike doesn't fluster him.
        state.busy = memoryPressed || cpuBusyInARow >= 2
        return typingResumed
    }

    /// The share of CPU time spent working since the last call, 0 to 1.
    private func cpuLoad() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let ticks = info.cpu_ticks
        let busy = UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3)
        let total = busy + UInt64(ticks.2)
        defer { lastTicks = (busy, total) }
        guard let lastTicks, total > lastTicks.total else { return nil }
        return Double(busy - lastTicks.busy) / Double(total - lastTicks.total)
    }

    private func watchMemory() {
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let pressure = self.pressure else { return }
                self.memoryPressed = pressure.data.contains(.critical)
                self.update { $0.busy = self.memoryPressed || self.cpuBusyInARow >= 2 }
            }
        }
        source.activate()
        pressure = source
        // The source reports changes only, so the level at launch is read
        // once here. 4 is critical, the same value as the source's.
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
            memoryPressed = level == 4
        }
    }

    private func watchBattery() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<Mac>.fromOpaque(context).takeUnretainedValue().readBattery()
            }
        }, context)?.takeRetainedValue()
        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func readBattery() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return }
        var drained = false
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue,
                  let capacity = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            drained = drained || capacity * 100 < 20 * maximum
        }
        update { $0.drained = drained }
    }

    private func update(_ change: (inout MacState) -> Void) {
        let before = state
        change(&state)
        if state != before {
            onChange()
        }
    }
}
