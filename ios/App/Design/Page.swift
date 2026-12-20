import SwiftUI

/// Scrolling page or sheet (#scroll, main): side margin of the layout, ground and text colour
/// of the palette. A `Cover` as first view reaches to both edges.
struct PageScroll<Content: View>: View {
    @ViewBuilder var content: Content

    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(palette.text)
        .background(palette.background)
    }
}

/// Picture at the top of a page (.cover) with the fades of the layout, holding the header and
/// the title. The height follows the width like in the layout and grows with large type.
struct Cover<Content: View>: View {
    let art: CoverArt
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Keeps the height at a share of the width.
            Color.clear
                .aspectRatio(1 / art.heightRatio, contentMode: .fit)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 4)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background { CoverPicture(art: art) }
        .foregroundStyle(art.text)
        .padding(.horizontal, -Theme.gutter)
    }
}

/// The picture cropped like `background-size: cover` at the focus of the art, faded into the
/// colour above and the ground below.
private struct CoverPicture: View {
    let art: CoverArt

    var body: some View {
        GeometryReader { proxy in
            art.top
                .overlay(alignment: .topLeading) {
                    if let image = art.image, image.size.width > 0, image.size.height > 0 {
                        let size = proxy.size
                        let scale = max(size.width / image.size.width, size.height / image.size.height)
                        let width = image.size.width * scale
                        let height = image.size.height * scale
                        Image(uiImage: image)
                            .resizable()
                            .frame(width: width, height: height)
                            .offset(x: (size.width - width) * art.focus.x, y: (size.height - height) * art.focus.y)
                    }
                }
                .overlay {
                    LinearGradient(stops: [
                        Gradient.Stop(color: art.top, location: 0),
                        Gradient.Stop(color: art.top.opacity(0), location: art.clearFrom),
                        Gradient.Stop(color: art.bottom.opacity(0), location: art.clearTo),
                        Gradient.Stop(color: art.bottom, location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Lead on a cover (.lead): small uppercase line with an arrow, the title below; with an
/// action the whole lead is one button. The title is set by the page, e.g.
/// `Text("Normal").serif(58)`.
struct CoverLead<Title: View>: View {
    let eyebrow: String
    var action: (() -> Void)? = nil
    @ViewBuilder var title: Title

    var body: some View {
        let lead = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(eyebrow)
                    .eyebrow()
                if action != nil {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .medium))
                        .accessibilityHidden(true)
                }
            }
            title
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        if let action {
            Button(action: action) { lead }
                .buttonStyle(.pressable)
        } else {
            lead
                .accessibilityElement(children: .combine)
        }
    }
}

/// Header of every page (header): date, sample notice with its dot (.demo) and the two
/// buttons for the band sheet and the profile (.quick). Takes the text colour of the cover
/// or page around it.
struct PageHeader: View {
    let date: String
    /// "Beispielwerte" or "Beispielwerte außer Puls"; nil once the page shows only real values.
    let sample: String?
    let model: AppModel
    let navigator: Navigator

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(date)
                    .font(.subheadline.weight(.semibold))
                    .tracking(-0.45)
                if let sample {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.sampleMark)
                            .frame(width: 6, height: 6)
                        Text(sample)
                            .font(.caption2.weight(.medium))
                            .tracking(0.23)
                    }
                    .opacity(0.76)
                    .accessibilityElement(children: .combine)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                Button {
                    navigator.show(.band)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "watch.analog")
                            .font(.system(size: 16))
                        Text(bandState)
                            .font(.footnote.monospacedDigit())
                            .lineLimit(1)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Armband und Sync")
                .accessibilityValue(bandState)
                Button {
                    navigator.show(.profile)
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 21))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.pressable)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Theme.headerDivider)
                        .frame(width: 1)
                        .accessibilityHidden(true)
                }
                .accessibilityLabel("Profil und Ziele")
            }
        }
        .frame(minHeight: 52)
    }

    private var bandState: String {
        switch model.phase {
        case .downloading:
            return "Sync …"
        case .ready:
            guard let percent = model.report?.connection.batteryPercent else { return "Verbunden" }
            return "\(Int(percent.rounded())) %"
        case .connecting:
            // With automatic sync the app waits here until the band is in range.
            return model.autoSync ? "Offline" : "Verbindet"
        case .preparing:
            return "Verbindet"
        case .idle, .scanning:
            return "Offline"
        }
    }
}

/// Last line of every page (footer).
struct PageFooter: View {
    var text = "Eigene Näherungen, kein Medizinprodukt."

    @Environment(\.palette) private var palette

    var body: some View {
        Text(text)
            .font(.legend)
            .foregroundStyle(palette.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
    }
}

/// Title row of a sheet: serif title and close button. Without `onClose` only the title,
/// for a page pushed inside a sheet, which has the back button of the bar instead.
struct SheetHeader: View {
    let title: String
    let onClose: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .serif(30, relativeTo: .title)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .medium))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Schließen")
            }
        }
        .frame(minHeight: 44)
        // At the top of a sheet the title sits under the grabber, which does not count as
        // safe area; on a pushed page it sits under the bar.
        .padding(.top, onClose == nil ? 14 : 30)
    }
}

extension View {
    /// Dark sheet: palette "Blatt" for all building blocks, dark system controls, own ground
    /// and a visible grabber. Put it on the root view of every sheet.
    func sheetStyle() -> some View {
        environment(\.palette, .sheet)
            .environment(\.colorScheme, .dark)
            // UIKit parts of the sheet (bar of pushed pages, keyboard, confirmation dialogs)
            // follow the presentation, not the environment.
            .preferredColorScheme(.dark)
            .tint(Palette.sheet.accent)
            .presentationBackground(Palette.sheet.background)
            .presentationDragIndicator(.visible)
    }
}
