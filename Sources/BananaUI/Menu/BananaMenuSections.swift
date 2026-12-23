import SwiftUI

/// The parts of a right-click menu, from top to bottom.
public enum BananaMenuSection {
    case actions([BananaMenuAction])
    /// Days to move something to; one that opens a page sits beside the title.
    case days(title: String, [BananaMenuChoice])
    /// Short alternatives on one track, such as priorities.
    case options(title: String, symbol: String, [BananaMenuChoice])
    case rows([BananaMenuRow])

    public var isEmpty: Bool {
        switch self {
        case .actions(let items): items.isEmpty
        case .days(_, let items): items.isEmpty
        case .options(_, _, let items): items.isEmpty
        case .rows(let items): items.isEmpty
        }
    }

    fileprivate var height: CGFloat {
        switch self {
        case .actions(let items): BananaMenuActions.height(for: items)
        case .days: BananaMenuDays.height
        case .options: 34
        case .rows(let items): CGFloat(items.count) * BananaMenuMetrics.rowHeight
        }
    }

    /// A track belongs with the rows below it.
    fileprivate var hasDivider: Bool {
        if case .options = self { false } else { true }
    }

    fileprivate var pages: [BananaMenuPage] {
        switch self {
        case .actions, .options: []
        case .days(_, let items): items.compactMap(\.command.page)
        case .rows(let items): items.compactMap(\.command.page)
        }
    }

    /// The most room the menu takes on any page, so it stays where it opened.
    public static func maximumHeight(for sections: [BananaMenuSection]) -> CGFloat {
        let shown = sections.filter { !$0.isEmpty }
        let main = shown.map(\.height).reduce(0, +)
            + CGFloat(shown.dropLast().filter(\.hasDivider).count) * BananaMenuMetrics.dividerHeight
        return shown.flatMap(\.pages).map(\.height).reduce(main, max) + BananaMenuMetrics.inset * 2
    }
}

public enum BananaMenuCommand {
    case perform(() -> Void)
    /// Replaces the menu's content, with a way back.
    case open(BananaMenuPage)

    fileprivate var page: BananaMenuPage? {
        if case .open(let page) = self { page } else { nil }
    }
}

public struct BananaMenuChoice {
    public let title: String
    public var symbol: String? = nil
    /// The day of the month, in place of a symbol.
    public var number: String? = nil
    /// Shown in place of a title too long for its column, such as the weekday.
    public var caption: String? = nil
    /// The exact outcome, such as the date.
    public var help = ""
    public var isSelected = false
    public var enabled = true
    public let command: BananaMenuCommand

    public init(
        title: String, symbol: String? = nil, number: String? = nil, caption: String? = nil,
        help: String = "", isSelected: Bool = false, enabled: Bool = true, command: BananaMenuCommand
    ) {
        self.title = title
        self.symbol = symbol
        self.number = number
        self.caption = caption
        self.help = help
        self.isSelected = isSelected
        self.enabled = enabled
        self.command = command
    }

}

public struct BananaMenuRow {
    public let title: String
    public let symbol: String
    public var value: String? = nil
    public var valueColor: Color? = nil
    public var enabled = true
    public let command: BananaMenuCommand

    public init(
        title: String, symbol: String, value: String? = nil, valueColor: Color? = nil, enabled: Bool = true,
        command: BananaMenuCommand
    ) {
        self.title = title
        self.symbol = symbol
        self.value = value
        self.valueColor = valueColor
        self.enabled = enabled
        self.command = command
    }

}

public struct BananaMenuPage {
    let title: String
    let height: CGFloat
    /// Receives the menu's accent and what closes the menu.
    let content: (Color, @escaping () -> Void) -> AnyView

    public struct Option: Identifiable {
        public let id: String
        let title: String
        let color: Color
        let isSelected: Bool
        let action: () -> Void

        public init(id: String, title: String, color: Color, isSelected: Bool, action: @escaping () -> Void) {
            self.id = id
            self.title = title
            self.color = color
            self.isSelected = isSelected
            self.action = action
        }
    }

    /// A list to choose one from, such as calendars. Long ones scroll.
    public static func options(title: String, _ options: [Option]) -> BananaMenuPage {
        let listHeight = min(CGFloat(options.count) * BananaMenuMetrics.rowHeight, 270)
        return BananaMenuPage(title: title, height: listHeight + 36) { accent, close in
            AnyView(ScrollView {
                VStack(spacing: 0) {
                    ForEach(options) { option in
                        BananaMenuRowButton(title: option.title, dot: option.color, isSelected: option.isSelected, accent: accent) {
                            close()
                            if !option.isSelected { option.action() }
                        }
                    }
                }
            }
            .bouncesOnlyWhenScrollable()
            .frame(height: listHeight))
        }
    }

    public init(title: String, height: CGFloat, content: @escaping (Color, @escaping () -> Void) -> AnyView) {
        self.title = title
        self.height = height
        self.content = content
    }

}

private extension View {
    @ViewBuilder
    func bouncesOnlyWhenScrollable() -> some View {
        if #available(macOS 13.3, iOS 16.4, *) { scrollBounceBehavior(.basedOnSize) } else { self }
    }
}

/// Lays out a menu's sections inside a `BananaContextMenu`.
public struct BananaMenuSections: View {
    let sections: [BananaMenuSection]
    let accent: Color
    let card: Color
    let close: () -> Void
    @State private var page: BananaMenuPage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(sections: [BananaMenuSection], accent: Color, card: Color, close: @escaping () -> Void) {
        self.sections = sections
        self.accent = accent
        self.card = card
        self.close = close
    }

    public var body: some View {
        if let page {
            pageCard(page)
        } else {
            let shown = sections.filter { !$0.isEmpty }
            ForEach(shown.indices, id: \.self) { index in
                section(shown[index])
                if index < shown.count - 1, shown[index].hasDivider { BananaMenuDivider() }
            }
        }
    }

    private func run(_ command: BananaMenuCommand) {
        switch command {
        case .perform(let action):
            close()
            action()
        case .open(let next):
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) { page = next }
        }
    }

    @ViewBuilder
    private func section(_ section: BananaMenuSection) -> some View {
        switch section {
        case .actions(let items):
            BananaMenuActions(actions: items.map { item in
                BananaMenuAction(title: item.title, symbol: item.symbol, destructive: item.destructive, enabled: item.enabled) {
                    run(.perform(item.action))
                }
            }, accent: accent)
        case .days(let title, let items):
            BananaMenuDays(title: title, choices: items, accent: accent, run: run)
        case .options(let title, let symbol, let items):
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { index in
                        BananaMenuOptionSegment(choice: items[index], accent: accent, card: card) { run(items[index].command) }
                    }
                }
                .padding(2)
                .background(accent.opacity(0.08), in: Capsule())
            }
            .padding(.leading, 8)
            .frame(height: 34, alignment: .top)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        case .rows(let items):
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                BananaMenuRowButton(title: item.title, symbol: item.symbol, dot: item.valueColor, value: item.value,
                                    opensPage: item.command.page != nil, accent: accent) { run(item.command) }
                    .disabled(!item.enabled)
                    .opacity(item.enabled ? 1 : 0.42)
            }
        }
    }

    @ViewBuilder
    private func pageCard(_ page: BananaMenuPage) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) { self.page = nil }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 18)
                Text(page.title)
                    .font(.bananaMenu(12.5, weight: .semibold))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: BananaMenuMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(BananaMenuRowStyle(tint: accent))
        .accessibilityHint(BananaMenuTheme.current.backLabel)
        page.content(accent, close)
            .padding(.top, 6)
    }
}

/// The days as plain dates in a row, so the menu shows where the item goes.
private struct BananaMenuDays: View {
    static let height: CGFloat = 82
    let title: String
    let choices: [BananaMenuChoice]
    let accent: Color
    let run: (BananaMenuCommand) -> Void

    var body: some View {
        let days = choices.filter { $0.command.page == nil }
        let pages = choices.filter { $0.command.page != nil }
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                Text(title)
                    .font(.bananaMenu(11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
                Spacer(minLength: 8)
                ForEach(pages.indices, id: \.self) { index in
                    Button { run(pages[index].command) } label: {
                        HStack(spacing: 4) {
                            Text(pages[index].title).font(.bananaMenu(11, weight: .semibold))
                            Image(systemName: "chevron.right").font(.system(size: 8.5, weight: .semibold))
                        }
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(BananaMenuRowStyle(tint: accent))
                }
            }
            .frame(height: 24)
            HStack(spacing: 4) {
                ForEach(days.indices, id: \.self) { index in
                    BananaMenuDayButton(choice: days[index], accent: accent) { run(days[index].command) }
                }
            }
        }
        .frame(height: Self.height, alignment: .top)
    }
}

private struct BananaMenuDayButton: View {
    let choice: BananaMenuChoice
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Group {
                    if let number = choice.number {
                        Text(number).font(.bananaMenu(18, weight: .semibold)).monospacedDigit()
                    } else if let symbol = choice.symbol {
                        Image(systemName: symbol).font(.system(size: 15, weight: .semibold))
                    }
                }
                .foregroundStyle(accent)
                .frame(height: 22)
                Text(choice.caption ?? choice.title)
                    .font(.bananaMenu(11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(height: 15)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(BananaMenuRowStyle(tint: accent))
        .disabled(!choice.enabled)
        .opacity(choice.enabled ? 1 : 0.38)
        .help(choice.help)
        .accessibilityLabel(choice.title)
        .accessibilityHint(choice.help)
    }
}

private struct BananaMenuOptionSegment: View {
    let choice: BananaMenuChoice
    let accent: Color
    let card: Color
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(choice.title)
                .font(.bananaMenu(11, weight: .semibold))
                .foregroundStyle(choice.isSelected ? card : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background(accent.opacity(choice.isSelected ? 1 : isHovered ? 0.12 : 0), in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.1), value: isHovered)
        .accessibilityAddTraits(choice.isSelected ? .isSelected : [])
    }
}
