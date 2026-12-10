import SwiftUI

/// Title of a screen with a small line above it and an optional button on the right.
struct ScreenHeader<Trailing: View>: View {
    let subtitle: String
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(subtitle)
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
                Text(title)
                    .font(.screenTitle)
                    .foregroundStyle(Theme.text)
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 4)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(subtitle: String, title: String) {
        self.init(subtitle: subtitle, title: title) { EmptyView() }
    }
}

/// Dark card, the basic container of every screen.
struct Card<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.heroRadius, style: .continuous))
    }
}

/// Coloured card at the top of a screen with the most important value.
struct HeroCard<Content: View>: View {
    let topic: Topic
    let label: String
    let value: String
    var badge: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.label)
                        .opacity(0.75)
                    Text(value)
                        .font(.heroValue)
                }
                Spacer(minLength: 0)
                if let badge {
                    Pill(text: badge, style: .onColor)
                }
            }
            content
        }
        .foregroundStyle(Theme.onColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(topic.color, in: RoundedRectangle(cornerRadius: Theme.heroRadius, style: .continuous))
    }
}

extension HeroCard where Content == EmptyView {
    init(topic: Topic, label: String, value: String, badge: String? = nil) {
        self.init(topic: topic, label: label, value: value, badge: badge) { EmptyView() }
    }
}

/// Small card in a two or three column grid.
struct MetricTile: View {
    let label: String
    let value: String
    var unit: String?
    var topic: Topic?
    var detail: String?
    /// 0...1, drawn as a bar under the value.
    var progress: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let topic {
                TopicLabel(topic: topic, text: label)
            } else {
                Text(label)
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
            }
            ValueText(value: value, unit: unit, font: .cardValue)
            if let progress {
                StepBar(fraction: progress, color: topic?.color ?? Theme.text)
            }
            if let detail {
                Text(detail)
                    .font(.note)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
    }
}

/// Large number with a small unit behind it.
struct ValueText: View {
    let value: String
    var unit: String?
    var font: Font = .cardValue

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(font)
                .foregroundStyle(Theme.text)
            if let unit {
                Text(unit)
                    .font(.unit)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Coloured dot and name of the topic, the heading of a card.
struct TopicLabel: View {
    let topic: Topic
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(topic.color)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(text)
                .font(.label)
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// Heading of a card with a pill on the right.
struct CardHeader: View {
    let topic: Topic?
    let title: String
    var pill: String?
    var pillStyle: Pill.Style = .neutral

    var body: some View {
        HStack {
            if let topic {
                TopicLabel(topic: topic, text: title)
            } else {
                Text(title)
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 8)
            if let pill {
                Pill(text: pill, style: pillStyle)
            }
        }
    }
}

struct Pill: View {
    enum Style {
        case neutral
        case onColor
        case notice
    }

    let text: String
    var style: Style = .neutral

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch style {
        case .neutral: Theme.secondary
        case .onColor: Theme.text
        case .notice: Theme.onColor
        }
    }

    private var background: Color {
        switch style {
        case .neutral: Theme.raised
        case .onColor: Theme.onColor
        case .notice: Theme.amber
        }
    }
}

/// Marks a screen whose numbers are made up. Stays until the evaluation is built.
struct SampleNotice: View {
    var text = "Beispielwerte, Auswertung folgt"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "flask")
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.onColor)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.amber, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Centered small text at the end of a screen.
struct FootNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.note)
            .foregroundStyle(Theme.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }
}

/// Text block in a card, for explanations.
struct CardNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.note)
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Progress towards a goal as a thin bar.
struct StepBar: View {
    /// 0...1, larger values are drawn full.
    let fraction: Double
    let color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.raised)
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded())) Prozent")
    }
}

extension View {
    /// Small "Beispiel" mark in the top right corner of a tile whose numbers are made up,
    /// on a screen that already shows real values elsewhere.
    func sampleMark() -> some View {
        overlay(alignment: .topTrailing) {
            Pill(text: "Beispiel", style: .notice)
                .padding(12)
                .accessibilityLabel("Beispielwerte")
        }
    }
}
