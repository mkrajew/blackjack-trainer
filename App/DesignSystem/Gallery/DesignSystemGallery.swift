import SwiftUI

/// Every token and component of the DesignSystem on one screen, for checking them on a device in light and dark
/// mode, at large text sizes and with Reduce Motion. Push it inside a `NavigationStack`.
///
/// A developer screen: its own text is not localized (`Text(verbatim:)`), so translators never see it. The
/// components it shows use their real, localized strings.
public struct DesignSystemGallery: View {
    public init() {}

    public var body: some View {
        List {
            Section {
                row("Colors", systemImage: "paintpalette") { ColorsPage() }
                row("Typography", systemImage: "textformat") { TypographyPage() }
                row("Spacing and radii", systemImage: "ruler") { LayoutPage() }
            } header: {
                Text(verbatim: "Foundations")
            }
            Section {
                row("Playing cards", systemImage: "suit.spade") { CardsPage() }
                row("Flashcard board", systemImage: "square.grid.3x3") { FlashcardBoardPage() }
                row("Count check", systemImage: "number") { CountCheckPage() }
                row("Chart fragment", systemImage: "tablecells") { ChartFragmentPage() }
                row("Controls", systemImage: "switch.2") { ControlsPage() }
                row("Haptics", systemImage: "iphone.radiowaves.left.and.right") { HapticsPage() }
            } header: {
                Text(verbatim: "Components")
            }
        }
        .navigationTitle(Text(verbatim: "Design system"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(
        _ title: String,
        systemImage: String,
        @ViewBuilder destination: @escaping () -> some View
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            Label {
                Text(verbatim: title)
            } icon: {
                Image(systemName: systemImage)
            }
        }
    }
}

/// A text size menu in the toolbar of a gallery page, so accessibility sizes can be checked without leaving the app.
struct GalleryTextSize: ViewModifier {
    @State private var size: DynamicTypeSize?

    private static let sizes: [(String, DynamicTypeSize?)] = [
        ("System", nil),
        ("Large (default)", .large),
        ("xxx Large", .xxxLarge),
        ("Accessibility 3", .accessibility3),
        ("Accessibility 5", .accessibility5),
    ]

    func body(content: Content) -> some View {
        content
            .modifier(OptionalTextSize(size: size))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker(selection: $size) {
                            ForEach(Self.sizes, id: \.0) { name, value in
                                Text(verbatim: name).tag(value)
                            }
                        } label: {
                            Text(verbatim: "Text size")
                        }
                    } label: {
                        Label {
                            Text(verbatim: "Text size")
                        } icon: {
                            Image(systemName: "textformat.size")
                        }
                    }
                }
            }
    }
}

private struct OptionalTextSize: ViewModifier {
    let size: DynamicTypeSize?

    func body(content: Content) -> some View {
        if let size {
            content.dynamicTypeSize(size)
        } else {
            content
        }
    }
}

extension View {
    func galleryTextSizeMenu() -> some View {
        modifier(GalleryTextSize())
    }

    /// A section title on a gallery page that is not a `List`.
    func gallerySection(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(verbatim: title)
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
                .textCase(.uppercase)
            self
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Gallery") {
    NavigationStack {
        DesignSystemGallery()
    }
}
