import WidgetKit
import SwiftUI

struct FavoriteEntry: TimelineEntry { let date: Date }

struct FavoriteProvider: TimelineProvider {
    func placeholder(in context: Context) -> FavoriteEntry { FavoriteEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (FavoriteEntry) -> Void) {
        completion(placeholder(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<FavoriteEntry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}

struct FavoriteView: View {
    let charcoal = Color(red: 0.09, green: 0.09, blue: 0.08)
    var content: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: "dpad.fill").font(.largeTitle).foregroundColor(Color(red: 0.95, green: 0.36, blue: 0.24))
            Spacer()
            Text("AirTrol").font(.headline)
            Text("Open favorite").font(.caption)
        }.foregroundColor(.white).frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(URL(string: "airtrol://favorite"))
    }
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for: .widget) { charcoal }
        } else {
            content.padding().background(charcoal)
        }
    }
}

@main
struct FavoriteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AirTrolFavorite", provider: FavoriteProvider()) { _ in FavoriteView() }
            .configurationDisplayName("AirTrol")
            .description("Open the first remote in your favorites.")
            .supportedFamilies([.systemSmall])
    }
}
