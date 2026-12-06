import AppIntents
import UIKit

// Build 179: a ready-made "Start ScreenLink" action for the iPhone Shortcuts app. It shows up by itself
// (no link to type), so a car automation is: Shortcuts → Automation → Bluetooth (your car) or Wi-Fi →
// Run Immediately → Start ScreenLink. It opens ScreenLink and taps Start (YouTube opens too when the
// "Open YouTube after Start" switch is on).
@available(iOS 16.0, *)
struct StartScreenLinkIntent: AppIntent {
    static var title: LocalizedStringResource = "Start ScreenLink"
    static var description = IntentDescription("Opens ScreenLink and starts it for the car, like tapping Start.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        // Give the app a moment to come to the front, then use the same route as the Start widget.
        try? await Task.sleep(nanoseconds: 600_000_000)
        if let url = URL(string: "screenlink://start-youtube") { _ = await UIApplication.shared.open(url) }
        return .result()
    }
}

@available(iOS 17.0, *)
struct ScreenLinkShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartScreenLinkIntent(),
                    phrases: ["Start \(.applicationName)", "Start \(.applicationName) in the car", "Connect \(.applicationName)"],
                    shortTitle: "Start ScreenLink",
                    systemImageName: "car.side.fill")
    }
}
