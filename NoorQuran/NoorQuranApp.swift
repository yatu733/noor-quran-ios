import SwiftUI
import WebKit
import UserNotifications
import WidgetKit

@main
struct NoorQuranApp: App {
    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .background(Color(red: 15/255, green: 81/255, blue: 50/255).ignoresSafeArea())
                .preferredColorScheme(nil)
        }
    }
}

struct ContentView: View {
    var body: some View {
        OfflineQuranWebView()
            .ignoresSafeArea(.all, edges: .bottom)
    }
}

struct OfflineQuranWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "iOSBridge")

        let shimJS = """
        window.AndroidBridge = {
          syncWidgetData: function(streak, freezes, doneToday, currentDate) {
            window.webkit.messageHandlers.iOSBridge.postMessage({
              action: 'syncWidgetData',
              streak: streak,
              freezes: freezes,
              doneToday: doneToday,
              currentDate: currentDate
            });
          },
          showNotification: function(title, body) {
            window.webkit.messageHandlers.iOSBridge.postMessage({
              action: 'showNotification',
              title: title,
              body: body
            });
          },
          scheduleDailyReminder: function(timeHHMM) {
            window.webkit.messageHandlers.iOSBridge.postMessage({
              action: 'scheduleDailyReminder',
              timeHHMM: timeHHMM
            });
          },
          backupToGoogleDrive: function(jsonContent) {
            window.webkit.messageHandlers.iOSBridge.postMessage({
              action: 'backupData',
              jsonContent: jsonContent
            });
          }
        };
        """
        let userScript = WKUserScript(source: shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        contentController.addUserScript(userScript)
        config.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 15/255, green: 81/255, blue: 50/255, alpha: 1.0)
        webView.scrollView.bounces = false
        context.coordinator.webView = webView

        if let indexURL = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www") {
            let wwwDir = indexURL.deletingLastPathComponent()
            webView.loadFileURL(indexURL, allowingReadAccessTo: wwwDir)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKScriptMessageHandler {
        weak var webView: WKWebView?

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let action = body["action"] as? String else { return }

            switch action {
            case "syncWidgetData":
                let streak = body["streak"] as? Int ?? 0
                let freezes = min(2, max(0, body["freezes"] as? Int ?? 2))
                let doneToday = body["doneToday"] as? Bool ?? false
                let currentDate = body["currentDate"] as? String ?? ""
                let defaults = UserDefaults(suiteName: "group.com.noorquran.app") ?? UserDefaults.standard
                defaults.set(streak, forKey: "streak_current")
                defaults.set(freezes, forKey: "streak_freezes")
                defaults.set(doneToday, forKey: "streak_done_today")
                defaults.set(currentDate, forKey: "streak_date")
                WidgetCenter.shared.reloadAllTimelines()

            case "showNotification":
                let title = body["title"] as? String ?? "نور القرآن"
                let text = body["body"] as? String ?? "حان وقت وردك اليومي!"
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = text
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
                UNUserNotificationCenter.current().add(req)

            case "scheduleDailyReminder":
                if let timeStr = body["timeHHMM"] as? String {
                    let parts = timeStr.split(separator: ":")
                    if parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) {
                        let center = UNUserNotificationCenter.current()
                        center.removePendingNotificationRequests(withIdentifiers: ["noor_daily_reminder"])
                        let content = UNMutableNotificationContent()
                        content.title = "نور القرآن — تذكير الورد اليومي"
                        content.body = "حان وقت مراجعة وردك القرآني اليومي والحفاظ على حماستك!"
                        content.sound = .default
                        var dc = DateComponents()
                        dc.hour = h
                        dc.minute = m
                        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                        let req = UNNotificationRequest(identifier: "noor_daily_reminder", content: content, trigger: trigger)
                        center.add(req)
                    }
                }

            case "backupData":
                if let jsonStr = body["jsonContent"] as? String {
                    DispatchQueue.main.async {
                        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("NoorQuran_Backup.json")
                        do {
                            try jsonStr.write(to: tempURL, atomically: true, encoding: .utf8)
                            let av = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
                            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                               let root = scene.windows.first?.rootViewController {
                                av.popoverPresentationController?.sourceView = root.view
                                root.present(av, animated: true)
                            }
                            self.webView?.evaluateJavaScript("window.onNativeBackupSaved && window.onNativeBackupSaved(true);")
                        } catch {
                            self.webView?.evaluateJavaScript("window.onNativeBackupSaved && window.onNativeBackupSaved(false);")
                        }
                    }
                }

            default:
                break
            }
        }
    }
}
