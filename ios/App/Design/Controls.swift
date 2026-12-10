import SwiftUI

/// Segments in a dark track, for the period on "Verlauf" and the sex in the settings.
struct SegmentedControl<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var label: String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.system(.subheadline, design: .rounded, weight: selected ? .heavy : .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Theme.onColor : Theme.secondary)
                        .background(selected ? Theme.text : Color.clear,
                                    in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

enum ChartMode: Hashable {
    case bars
    case line
}

/// Two small buttons on a chart card: bars or line.
struct ChartModeToggle: View {
    @Binding var mode: ChartMode

    var body: some View {
        HStack(spacing: 0) {
            button(.bars, symbol: "chart.bar.fill", label: "Balken")
            button(.line, symbol: "chart.xyaxis.line", label: "Verlauf")
        }
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Darstellung")
    }

    private func button(_ value: ChartMode, symbol: String, label: String) -> some View {
        let selected = mode == value
        return Button {
            mode = value
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .frame(width: 44, height: 36)
                .foregroundStyle(selected ? Theme.onColor : Theme.secondary)
                .background(selected ? Theme.text : Color.clear,
                            in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Row in a card: label on the left, anything on the right, separator above all but the
/// first row.
struct SettingsRow<Trailing: View>: View {
    let label: String
    var detail: String?
    var showsSeparator = true
    var tint: Color = Theme.text
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.rowLabel)
                    .foregroundStyle(tint)
                if let detail {
                    Text(detail)
                        .font(.note)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 52)
        .padding(.vertical, detail == nil ? 0 : 6)
        .overlay(alignment: .top) {
            if showsSeparator {
                Rectangle().fill(Theme.separator).frame(height: 1)
            }
        }
    }
}

/// Value on the right of a row.
struct RowValue: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.rowValue)
            .foregroundStyle(Theme.text)
    }
}

/// Number entry in a row. Takes over every value inside the range while typing, so
/// nothing is lost when the sheet closes; an empty field clears an optional value.
struct NumberField: View {
    let label: String
    let unit: String
    @Binding var value: Double?
    let range: ClosedRange<Double>
    var fractionDigits = 0
    var optional = true
    var showsSeparator = true

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        SettingsRow(label: label, showsSeparator: showsSeparator) {
            HStack(spacing: 8) {
                TextField("–", text: $text)
                    .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
                    .focused($focused)
                    .multilineTextAlignment(.center)
                    .font(.system(.body, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.text)
                    .frame(width: 76, height: 44)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityLabel(label)
                Text(unit)
                    .font(.unit)
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 44, alignment: .leading)
            }
        }
        .onAppear { text = format(value) }
        .onChange(of: text) { _, newText in take(newText) }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { text = format(value) }
        }
        .onChange(of: value) { _, newValue in
            if !focused { text = format(newValue) }
        }
    }

    private func take(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            if optional { value = nil }
            return
        }
        guard let number = Double(trimmed.replacingOccurrences(of: ",", with: ".")), range.contains(number) else { return }
        value = number
    }

    private func format(_ number: Double?) -> String {
        guard let number else { return "" }
        return number.formatted(.number.precision(.fractionLength(0...fractionDigits)).grouping(.never))
    }
}

/// Switch in the colours of the layout.
struct ThemedToggle: View {
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(label, isOn: $isOn)
            .labelsHidden()
            .tint(Theme.mint)
    }
}

/// Large round button, light or dark.
struct CapsuleButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        /// Dark button on a coloured hero card.
        case onColor
    }

    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.button)
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }

    private var foreground: Color {
        switch kind {
        case .primary: Theme.onColor
        case .secondary, .onColor: Theme.text
        }
    }

    private var background: Color {
        switch kind {
        case .primary: Theme.text
        case .secondary: Theme.raised
        case .onColor: Theme.onColor
        }
    }
}
