import Darwin
import Foundation

/// Время от старта процесса до появления главного экрана (НФТ-01).
/// Метрика Xcode XCTApplicationLaunchMetric заканчивает замер на первом кадре приложения;
/// здесь фиксируется момент, когда на экране уже есть «Обзор» с данными.
@MainActor
enum LaunchClock {
    /// Миллисекунды от запуска процесса до первого показа главного экрана; nil, пока экран не показан.
    private(set) static var homeShownMs: Int?

    static func markHomeShown() {
        guard homeShownMs == nil, let start = processStart() else { return }
        homeShownMs = Int((Date.now.timeIntervalSince(start) * 1000).rounded())
    }

    /// Момент старта процесса из ядра (sysctl KERN_PROC_PID).
    private static func processStart() -> Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return nil }
        let time = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: TimeInterval(time.tv_sec) + TimeInterval(time.tv_usec) / 1_000_000)
    }

    /// Показывать ли скрытую метку для UI-теста замера.
    static var isMeasuring: Bool { ProcessInfo.processInfo.arguments.contains("-measureLaunch") }
}
