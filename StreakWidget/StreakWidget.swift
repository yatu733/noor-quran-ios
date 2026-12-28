import WidgetKit
import SwiftUI

struct StreakEntry: TimelineEntry {
    let date: Date
    let streak: Int
    let freezes: Int
    let doneToday: Bool
}

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: Date(), streak: 7, freezes: 2, doneToday: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let entry = loadEntry()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> StreakEntry {
        let defaults = UserDefaults(suiteName: "group.com.noorquran.app") ?? UserDefaults.standard
        let streak = defaults.integer(forKey: "streak_current")
        let freezes = defaults.object(forKey: "streak_freezes") == nil ? 2 : min(2, max(0, defaults.integer(forKey: "streak_freezes")))
        let doneLast = defaults.bool(forKey: "streak_done_today")
        let lastDate = defaults.string(forKey: "streak_date") ?? ""
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")
        let today = df.string(from: Date())
        return StreakEntry(date: Date(), streak: streak, freezes: freezes, doneToday: doneLast && lastDate == today)
    }
}

struct StreakWidgetEntryView: View {
    var entry: StreakProvider.Entry

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 15/255, green: 81/255, blue: 50/255),
                    Color(red: 8/255, green: 48/255, blue: 29/255)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(spacing: 6) {
                Text("نور القرآن • الحماسة")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(red: 230/255, green: 193/255, blue: 102/255))
                Text("🔥 \(entry.streak) يوم")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(.white)
                Text("\(entry.doneToday ? "✓ أُنجز اليوم" : "⏳ بانتظار ورد اليوم") • ❄️ \(entry.freezes)/2")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 209/255, green: 250/255, blue: 229/255))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(10)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

@main
struct StreakWidget: Widget {
    let kind: String = "StreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StreakProvider()) { entry in
            if #available(iOS 17.0, *) {
                StreakWidgetEntryView(entry: entry)
                    .containerBackground(.clear, for: .widget)
            } else {
                StreakWidgetEntryView(entry: entry)
            }
        }
        .configurationDisplayName("عداد حماسة نور القرآن")
        .description("يعرض عدد أيام الحماسة والتجميدات المتبقية على الشاشة الرئيسية.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
