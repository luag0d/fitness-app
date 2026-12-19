import BandKit
import SwiftUI

/// The last night. Sample values until the sleep detection exists; the goal comes from
/// the profile.
struct SleepView: View {
    let profile: Profile

    var body: some View {
        let now = Date()
        let segments = SampleData.sleepSegments
        let inBed = segments.reduce(0) { $0 + $1.minutes }
        let calendar = Calendar.current
        let bedtime = calendar.date(bySettingHour: SampleData.bedtime.hour, minute: SampleData.bedtime.minute, second: 0,
                                    of: calendar.date(byAdding: .day, value: -1, to: now) ?? now) ?? now
        let wake = bedtime.addingTimeInterval(Double(inBed) * 60)
        ScreenScroll {
            ScreenHeader(subtitle: "Nacht auf \(now.formatted(.dateTime.weekday(.wide)))", title: "Schlaf")
            SampleNotice()
            HeroCard(topic: .sleep, label: "Geschlafen", value: DisplayFormat.hoursMinutes(SampleData.sleepMinutes),
                     badge: "Ziel \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h") {
                Text("im Bett \(DisplayFormat.hoursMinutes(inBed)) · \(DisplayFormat.time(bedtime)) bis \(DisplayFormat.time(wake))")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .opacity(0.75)
            }
            Card {
                TopicLabel(topic: .sleep, text: "Verlauf der Nacht")
                SleepTimeline(segments: segments,
                              labels: [DisplayFormat.time(bedtime), "02", "04", "06", DisplayFormat.time(wake)],
                              accessibilityText: "Zeitachse der Nacht, Beispielwerte: vier Schlafabschnitte, drei Wachphasen")
            }
            HStack(alignment: .top, spacing: 10) {
                MetricTile(label: "Effizienz", value: "\(SampleData.sleepEfficiency)", unit: "%", detail: "gut ab 85 %")
                MetricTile(label: "Wachzeit", value: "\(SampleData.awakeMinutes)", unit: "min", detail: "in der Nacht")
                MetricTile(label: "Aufwachen", value: "\(SampleData.awakenings)", unit: "mal", detail: "über 5 min")
            }
            .fixedSize(horizontal: false, vertical: true)
            Card(spacing: 0) {
                Text("Werte der Nacht")
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
                    .padding(.bottom, 6)
                nightRow(.pulse, "Ruhepuls", "\(DisplayFormat.number(SampleData.restingHeartRate)) /min", first: true)
                nightRow(.recovery, "HRV", "\(DisplayFormat.number(SampleData.hrv)) ms")
                nightRow(.breathing, "Atmung", "\(DisplayFormat.number(SampleData.respiratoryRate, digits: 1)) /min")
            }
            Card {
                CardHeader(topic: .sleep, title: "Regelmäßigkeit", pill: "7 Nächte")
                Text("Einschlafzeit streut um \(SampleData.onsetSpreadMinutes) min")
                    .font(.cardHeadline)
                    .foregroundStyle(Theme.text)
                SleepWindowChart(nights: SampleData.sleepWindows(now: now),
                                 accessibilityText: "Schlafzeiten der letzten sieben Nächte zwischen 22 und 9 Uhr, Beispielwerte")
                CardNote(text: "Bis 30 min Streuung gilt als sehr regelmäßig.")
            }
            FootNote(text: "Ruhiges Wachliegen zählt das Armband oft als Schlaf.")
        }
    }

    private func nightRow(_ topic: Topic, _ label: String, _ value: String, first: Bool = false) -> some View {
        SettingsRow(label: label, showsSeparator: !first) {
            RowValue(text: value)
        }
        .overlay(alignment: .leading) {
            Circle().fill(topic.color).frame(width: 8, height: 8).offset(x: -14)
        }
        .padding(.leading, 14)
    }
}
