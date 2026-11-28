import AppKit
import SwiftUI

struct QuotaBucket: Decodable {
    let remaining_fraction: Double
    let reset_time: String?
    let reset_in_seconds: Double?
}

struct ModelInfo: Decodable {
    let display_name: String?
}

struct ContextWindow: Decodable {
    let used_percentage: Double?
}

struct AgyUsagePayload: Decodable {
    let email: String?
    let plan_tier: String?
    let model: ModelInfo?
    let context_window: ContextWindow?
    let quota: [String: QuotaBucket]?
}

enum ThemeMode: String, CaseIterable, Identifiable {
    case auto, dark, light
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .auto:  return "circle.lefthalf.filled"
        case .dark:  return "moon.fill"
        case .light: return "sun.max.fill"
        }
    }

    var helpText: String {
        switch self {
        case .auto:  return "Follow System"
        case .dark:  return "Dark"
        case .light: return "Light"
        }
    }

    static var systemIsDark: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    var resolvedIsDark: Bool {
        switch self {
        case .auto:  return Self.systemIsDark
        case .dark:  return true
        case .light: return false
        }
    }

    var colorScheme: ColorScheme {
        resolvedIsDark ? .dark : .light
    }

    var nsAppearance: NSAppearance? {
        NSAppearance(named: resolvedIsDark ? .darkAqua : .aqua)
    }

    func apply(menu: NSMenu? = nil, view: NSView? = nil) {
        let app = nsAppearance
        NSApp.appearance = app
        menu?.appearance = app
        view?.appearance = app
        view?.window?.appearance = app
    }
}

final class UsageStore: ObservableObject {
    @Published var payload: AgyUsagePayload?
    @Published var lastModified: Date?
    @Published var now: Date = Date()
    @Published var theme: ThemeMode {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: "themeMode")
            onThemeChange?(theme)
        }
    }
    @Published var systemThemeTick: Int = 0

    private let fileURL: URL
    private var timer: Timer?
    var onUpdate: (() -> Void)?
    var onThemeChange: ((ThemeMode) -> Void)?

    init() {
        let saved = UserDefaults.standard.string(forKey: "themeMode") ?? "auto"
        theme = ThemeMode(rawValue: saved) ?? .auto
        fileURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".cache/agy-usage.json")
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            self.systemThemeTick += 1
            if self.theme == .auto {
                self.onThemeChange?(.auto)
            }
        }
        reload()
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.reload()
        }
    }

    func reload() {
        now = Date()
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let mod = attrs[.modificationDate] as? Date,
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(AgyUsagePayload.self, from: data) else {
            return
        }
        lastModified = mod
        payload = decoded
        onUpdate?()
    }

    func usedPercent(for key: String) -> Int? {
        guard let bucket = payload?.quota?[key] else { return nil }
        let used = max(0.0, min(1.0, 1.0 - bucket.remaining_fraction))
        return Int((used * 100.0).rounded())
    }

    func usedFraction(for key: String) -> Double {
        guard let bucket = payload?.quota?[key] else { return 0 }
        return max(0.0, min(1.0, 1.0 - bucket.remaining_fraction))
    }

    func resetText(for key: String) -> String {
        guard let bucket = payload?.quota?[key],
              let iso = bucket.reset_time,
              !iso.hasPrefix("1970-01-01") else { return "idle" }
        let fmt = ISO8601DateFormatter()
        guard let target = fmt.date(from: iso) else { return "" }
        let secs = Int(target.timeIntervalSince(now))
        if secs <= 0 { return "resetting" }
        let days = secs / 86400
        let hours = (secs % 86400) / 3600
        let mins = (secs % 3600) / 60
        if days > 0 { return "resets in \(days)d \(hours)h" }
        if hours > 0 { return "resets in \(hours)h \(mins)m" }
        return "resets in \(mins)m"
    }

    var updatedAgoText: String {
        guard let mod = lastModified else { return "Waiting for agy..." }
        let secs = max(0, Int(now.timeIntervalSince(mod)))
        if secs < 60 { return "Updated \(secs)s ago" }
        let mins = secs / 60
        if mins < 60 { return "Updated \(mins)m ago" }
        return "Updated \(mins / 60)h ago"
    }

    var menuBarTitle: String {
        guard let p5 = usedPercent(for: "gemini-5h") else {
            return "✦ --"
        }
        return "✦ \(p5)%"
    }
}

struct MeterRow: View {
    let title: String
    let subtitle: String
    let fraction: Double
    let tint: Color

    private var pct: Int { Int((fraction * 100.0).rounded()) }
    private var barColor: Color {
        if fraction >= 0.85 { return Color(red: 0.96, green: 0.36, blue: 0.36) }
        if fraction >= 0.65 { return Color(red: 0.95, green: 0.72, blue: 0.29) }
        return tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                if !subtitle.isEmpty {
                    Text("· \(subtitle)")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text("\(pct)%")
                    .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.10))
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(fraction > 0 ? 4 : 0, geo.size.width * fraction))
                }
            }
            .frame(height: 6)
        }
    }
}

struct UsagePopoverView: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("✦ Antigravity")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(store.updatedAgoText)
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
            }

            if let p = store.payload {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(p.email ?? "Signed in")
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        if let tier = p.plan_tier, !tier.isEmpty {
                            Text(tier)
                                .font(.system(size: 10.5, weight: .medium))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.18))
                                .foregroundColor(Color.blue)
                                .clipShape(Capsule())
                        }
                    }

                    Divider().opacity(0.4)

                    Text("Gemini")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .textCase(.uppercase)

                    MeterRow(
                        title: "5-hour",
                        subtitle: store.resetText(for: "gemini-5h"),
                        fraction: store.usedFraction(for: "gemini-5h"),
                        tint: Color(red: 0.12, green: 0.82, blue: 0.55)
                    )
                    MeterRow(
                        title: "Weekly",
                        subtitle: store.resetText(for: "gemini-weekly"),
                        fraction: store.usedFraction(for: "gemini-weekly"),
                        tint: Color(red: 0.35, green: 0.65, blue: 1.0)
                    )

                    Divider().opacity(0.4)

                    Text("3rd-Party (Claude / GPT)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .textCase(.uppercase)

                    MeterRow(
                        title: "5-hour",
                        subtitle: store.resetText(for: "3p-5h"),
                        fraction: store.usedFraction(for: "3p-5h"),
                        tint: Color(red: 0.68, green: 0.52, blue: 0.98)
                    )
                    MeterRow(
                        title: "Weekly",
                        subtitle: store.resetText(for: "3p-weekly"),
                        fraction: store.usedFraction(for: "3p-weekly"),
                        tint: Color(red: 0.68, green: 0.52, blue: 0.98)
                    )
                }
                .padding(12)
                .background(Color.primary.opacity(0.05))
                .cornerRadius(10)

                HStack(spacing: 8) {
                    Text(p.model?.display_name ?? "")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach(ThemeMode.allCases) { mode in
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    store.theme = mode
                                }
                            } label: {
                                Image(systemName: mode.symbol)
                                    .font(.system(size: 11, weight: .medium))
                                    .frame(width: 24, height: 20)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(store.theme == mode ? Color.primary.opacity(0.16) : Color.clear)
                                    )
                                    .foregroundColor(store.theme == mode ? .primary : .secondary)
                            }
                            .buttonStyle(.plain)
                            .help(mode.helpText)
                        }
                    }
                    .padding(2)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(Color.primary.opacity(0.06))
                    )
                    Button("Quit") { NSApp.terminate(nil) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            } else {
                Text("Waiting for ~/.cache/agy-usage.json ...")
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 12)
                HStack {
                    Spacer()
                    Button("Quit") { NSApp.terminate(nil) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(width: 320)
        .preferredColorScheme(store.theme.colorScheme)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var menu: NSMenu!
    private var hostingView: NSHostingView<UsagePopoverView>!
    private let store = UsageStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = store.menuBarTitle

        store.onUpdate = { [weak self] in
            guard let self = self else { return }
            self.statusItem.button?.title = self.store.menuBarTitle
        }

        menu = NSMenu()
        menu.delegate = self
        hostingView = NSHostingView(rootView: UsagePopoverView(store: store))
        hostingView.setFrameSize(hostingView.fittingSize)
        let item = NSMenuItem()
        item.view = hostingView
        menu.addItem(item)
        statusItem.menu = menu

        store.theme.apply(menu: menu, view: hostingView)
        store.onThemeChange = { [weak self] mode in
            guard let self = self else { return }
            mode.apply(menu: self.menu, view: self.hostingView)
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        store.reload()
        store.theme.apply(menu: menu, view: hostingView)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
