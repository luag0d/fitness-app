import SwiftUI

/// Button without a look of its own that dims while pressed (button:active) and while
/// disabled; the whole area is tappable. For rows, blocks and symbols.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableButtonBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

private struct PressableButtonBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.55 : 1) : 0.4)
    }
}

/// Wide button (.primary): the text colour of the palette as ground, the ground as text.
/// `prominent: false` is the quiet variant on the rule colour (e.g. "Abbrechen").
struct PrimaryButtonStyle: ButtonStyle {
    var prominent = true

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, prominent: prominent)
    }
}

private struct PrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool

    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(prominent ? palette.background : palette.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 51)
            .padding(.horizontal, 16)
            .background(prominent ? palette.text : palette.rule, in: shape)
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.55 : 1) : 0.4)
    }
}

/// Row of a list (.item): label on the left, value or small view on the right, at least
/// 56 pt high. A hairline separates it from the row above; the first row of a list passes
/// `showsRule: false`.
struct ListRow<Trailing: View>: View {
    let label: String
    var detail: String? = nil
    /// Colour of the label, e.g. the accent for a warning; the text colour if nil.
    var labelColor: Color? = nil
    var showsRule = true
    @ViewBuilder var trailing: Trailing

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.item)
                    .foregroundStyle(labelColor ?? palette.text)
                if let detail {
                    Text(detail)
                        .font(.note)
                        .foregroundStyle(palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
                .font(.item)
                .foregroundStyle(palette.text)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .overlay(alignment: .top) {
            if showsRule { Hairline() }
        }
    }
}

extension ListRow where Trailing == Text {
    /// Label and value as text, e.g. `ListRow(label: "Akkustand", value: "78 %")`.
    init(label: String, value: String, detail: String? = nil, showsRule: Bool = true) {
        self.init(label: label, detail: detail, showsRule: showsRule) {
            Text(value)
        }
    }
}

/// Row that opens something (.item with arrow): a sheet, a sub page or a confirmation.
struct LinkRow: View {
    let label: String
    /// Short text before the arrow, e.g. a warning.
    var value: String? = nil
    /// Colour of the value; grey if nil.
    var valueColor: Color? = nil
    /// Colour of the label; the text colour if nil.
    var labelColor: Color? = nil
    var showsRule = true
    let action: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(label)
                    .font(.item)
                    .foregroundStyle(labelColor ?? palette.text)
                Spacer(minLength: 8)
                if let value {
                    Text(value)
                        .font(.note)
                        .foregroundStyle(valueColor ?? palette.muted)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.muted)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .overlay(alignment: .top) {
                if showsRule { Hairline() }
            }
        }
        .buttonStyle(.pressable)
    }
}

/// Row with a switch (.item with .switch).
struct SwitchRow: View {
    let label: String
    @Binding var isOn: Bool
    var detail: String? = nil
    var showsRule = true

    @Environment(\.palette) private var palette

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.item)
                    .foregroundStyle(palette.text)
                if let detail {
                    Text(detail)
                        .font(.note)
                        .foregroundStyle(palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Theme.switchOn)
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .overlay(alignment: .top) {
            if showsRule { Hairline() }
        }
    }
}

enum ChartMode: Hashable {
    case bars
    case line
}

/// Line or bars (.tool): two 44 pt buttons, the active one in the accent on a soft circle.
struct ChartModeToggle: View {
    @Binding var mode: ChartMode

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            button(.line, symbol: "chart.xyaxis.line", label: "Linie")
            button(.bars, symbol: "chart.bar.fill", label: "Balken")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Diagrammtyp")
    }

    private func button(_ value: ChartMode, symbol: String, label: String) -> some View {
        let selected = mode == value
        return Button {
            mode = value
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(selected ? palette.accent : palette.muted)
                .frame(width: 44, height: 44)
                .background {
                    if selected {
                        Circle()
                            .fill(palette.accent.opacity(0.14))
                            .frame(width: 30, height: 30)
                    }
                }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Tabs with an underline (.tabs), e.g. 7, 28 and 90 days on Analyse.
struct SegmentedTabs<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    let label: String

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 20) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                        .foregroundStyle(selected ? palette.accent : palette.muted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(alignment: .bottom) {
                            if selected {
                                Rectangle()
                                    .fill(palette.accent)
                                    .frame(height: 2)
                            }
                        }
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) { Hairline() }
        .padding(.top, 8)
        .padding(.bottom, 20)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// Segments in a framed track, for the sex in the profile.
struct SegmentedControl<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var label: String

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(selected ? palette.background : palette.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selected ? palette.text : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.rule, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// Number entry in a list row (#sheet input). Takes over every value inside the range while
/// typing, so nothing is lost when the sheet closes; an empty field clears an optional value.
struct NumberField: View {
    let label: String
    let unit: String
    @Binding var value: Double?
    let range: ClosedRange<Double>
    var fractionDigits = 0
    var optional = true
    var showsRule = true

    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        ListRow(label: label, showsRule: showsRule) {
            HStack(spacing: 8) {
                TextField("–", text: $text)
                    .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
                    .focused($focused)
                    .multilineTextAlignment(.trailing)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(palette.text)
                    .padding(.horizontal, 8)
                    .frame(width: 85, height: 44)
                    .background(Color.white.opacity(0.53), in: shape)
                    .overlay {
                        shape.stroke(palette.rule, lineWidth: 1)
                    }
                    .accessibilityLabel(label)
                Text(unit)
                    .font(.note)
                    .foregroundStyle(palette.muted)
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
