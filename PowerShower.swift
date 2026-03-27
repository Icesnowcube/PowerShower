import AppKit
import Foundation

struct PowerReading {
    let watts: Double
    let voltageMV: Int
    let currentMA: Int
    let externalConnected: Bool
    let isCharging: Bool
    let adapterMaxWatts: Int?
    let timestamp: Date
}

enum PowerReader {
    static func fetch() throws -> PowerReading {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/ioreg")
        process.arguments = ["-r", "-c", "AppleSmartBattery", "-a"]

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw NSError(domain: "PowerShower", code: Int(process.terminationStatus))
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        guard
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [[String: Any]],
            let battery = plist.first
        else {
            throw NSError(domain: "PowerShower", code: 2)
        }

        guard
            let currentMA = battery["InstantAmperage"] as? Int,
            let voltageMV = battery["Voltage"] as? Int
        else {
            throw NSError(domain: "PowerShower", code: 3)
        }

        let externalConnected = (battery["ExternalConnected"] as? Bool) ?? false
        let isCharging = (battery["IsCharging"] as? Bool) ?? false
        let adapterDetails = battery["AdapterDetails"] as? [String: Any]
        let adapterMaxWatts = adapterDetails?["Watts"] as? Int

        let watts = (Double(currentMA) * Double(voltageMV)) / 1_000_000.0
        return PowerReading(
            watts: watts,
            voltageMV: voltageMV,
            currentMA: currentMA,
            externalConnected: externalConnected,
            isCharging: isCharging,
            adapterMaxWatts: adapterMaxWatts,
            timestamp: Date()
        )
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var timer: Timer?

    private let menu = NSMenu()
    private let valueItem = NSMenuItem(title: "读取中...", action: nil, keyEquivalent: "")
    private let detailItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let adapterItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let updatedItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "--.-W"

        menu.addItem(valueItem)
        menu.addItem(detailItem)
        menu.addItem(adapterItem)
        menu.addItem(.separator())
        menu.addItem(updatedItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 PowerShower", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu

        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func refresh() {
        do {
            let reading = try PowerReader.fetch()
            let shownWatts = abs(reading.watts)
            statusItem.button?.title = String(format: "%.1fW", shownWatts)

            let mode: String
            if !reading.externalConnected {
                mode = "放电/系统耗电"
            } else if reading.isCharging {
                mode = "充电/输入"
            } else {
                mode = "外接供电(未充电)"
            }
            valueItem.title = String(format: "功率: %.2f W (%@)", shownWatts, mode)
            detailItem.title = String(
                format: "电压: %.3f V, 电流: %d mA",
                Double(reading.voltageMV) / 1000.0,
                reading.currentMA
            )

            if let adapterMaxWatts = reading.adapterMaxWatts {
                adapterItem.title = "适配器协商上限: \(adapterMaxWatts) W"
            } else if reading.externalConnected {
                adapterItem.title = "适配器信息: 已连接"
            } else {
                adapterItem.title = "适配器信息: 未连接"
            }

            let formatter = DateFormatter()
            formatter.timeStyle = .medium
            formatter.dateStyle = .none
            updatedItem.title = "更新时间: \(formatter.string(from: reading.timestamp))"
        } catch {
            statusItem.button?.title = "ERR"
            valueItem.title = "读取失败: \(error.localizedDescription)"
            detailItem.title = "请检查系统权限或 ioreg 输出"
            adapterItem.title = ""
            updatedItem.title = ""
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
