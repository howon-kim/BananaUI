import SwiftUI

/// The parts of a menu, from top to bottom.
public enum BananaMenuSection {
    /// A compact identity block at the top of a menu, with optional subtitle and status badge.
    case header(BananaMenuHeader)
    /// Labelled progress gauges, such as usage quotas or resource bars.
    case meters([BananaMenuMeter])
    case actions([BananaMenuAction])
    /// Days to move something to; one that opens a page sits beside the title.
    case days(title: String, [BananaMenuChoice])
    /// Short alternatives on one track, such as priorities.
    case options(title: String, symbol: String, [BananaMenuChoice])
    case rows([BananaMenuRow])

    public var isEmpty: Bool {
        switch self {
        case .header(let header): header.isEmpty
        case .meters(let items): items.isEmpty
        case .actions(let items): items.isEmpty
        case .days(_, let items): items.isEmpty
        case .options(_, _, let items): items.isEmpty
        case .rows(let items): items.isEmpty
        }
    }

    fileprivate var height: CGFloat {
        switch self {
        case .header(let header): header.height
        case .meters(let items): BananaMenuMeters.height(for: items)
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
        case .header, .meters, .actions, .options: []
        case .days(_, let items): items.compactMap(\.command.page)
        case .rows(let items): items.compactMap(\.command.page)
        }
    }

    /// The most room the menu takes on any page, so it stays where it opened.
    public static func maximumHeight(for sections: [BananaMenuSection]) -> CGFloat {
        let shown = sections.filter { !$0.isEmpty }
        let main = shown.map(\.height).reduce(0, +)
            + CGFloat(shown.dropLast().filter(\.hasDivider).count) * BananaMenuMetrics.dividerHeight
        return shown.flatMap(\.pages).map(\.panelHeight).reduce(main + BananaMenuMetrics.inset * 2, max)
    }

    /// The room below the menu's top for every page to unfold downwards from its own row.
    public static func unfoldedHeight(for sections: [BananaMenuSection]) -> CGFloat {
        var result = maximumHeight(for: sections)
        var top = BananaMenuMetrics.inset
        for section in sections where !section.isEmpty {
            for (rowMidY, page) in section.pageRows {
                result = max(result, top + rowMidY - BananaSubmenuMetrics.collapsedHeight / 2 + page.panelHeight)
            }
            top += section.height + (section.hasDivider ? BananaMenuMetrics.dividerHeight : 0)
        }
        return result
    }

    /// Pages with the middle of the row that opens each, from the section's top.
    private var pageRows: [(CGFloat, BananaMenuPage)] {
        switch self {
        case .header, .meters, .actions, .options: []
        case .days: pages.map { (12, $0) }
        case .rows(let items):
            items.enumerated().compactMap { index, item in
                item.command.page.map { ((CGFloat(index) + 0.5) * BananaMenuMetrics.rowHeight, $0) }
            }
        }
    }
}

/// Top identity header for a menu: optional symbol, title, optional subtitle (clickable), and status badge.
public struct BananaMenuHeader {
    public let title: String
    public var subtitle: String? = nil
    public var symbol: String? = nil
    public var badge: String? = nil
    public var badgeColor: Color? = nil
    public var monospacedSubtitle: Bool = false
    public var subtitleAction: (() -> Void)? = nil

    public init(
        title: String,
        subtitle: String? = nil,
        symbol: String? = nil,
        badge: String? = nil,
        badgeColor: Color? = nil,
        monospacedSubtitle: Bool = false,
        subtitleAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.badge = badge
        self.badgeColor = badgeColor
        self.monospacedSubtitle = monospacedSubtitle
        self.subtitleAction = subtitleAction
    }

    var isEmpty: Bool {
        title.isEmpty && (subtitle?.isEmpty ?? true) && (badge?.isEmpty ?? true)
    }

    var hasSecondLine: Bool {
        subtitle != nil || badge != nil
    }

    var height: CGFloat {
        hasSecondLine ? 46 : 30
    }
}

/// One progress meter row: title, optional reset/detail caption, trailing value, and fill fraction (0...1).
public struct BananaMenuMeter {
    public let title: String
    public var detail: String? = nil
    public let value: String
    public let progress: Double
    public var tint: Color? = nil

    public init(
        title: String,
        detail: String? = nil,
        value: String,
        progress: Double,
        tint: Color? = nil
    ) {
        self.title = title
        self.detail = detail
        self.value = value
        self.progress = progress
        self.tint = tint
    }
}

public enum BananaMenuCommand {
    case perform(() -> Void)
    /// Unfolds a page over the menu, from the row that opens it.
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

    /// With its title row, hairline and insets. `height` counts 36 for the title.
    var panelHeight: CGFloat {
        height - 36 + BananaMenuMetrics.rowHeight + BananaMenuMetrics.dividerHeight + BananaMenuMetrics.inset * 2
    }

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
                .padding(.horizontal, BananaMenuMetrics.inset)
            }
            .bouncesOnlyWhenScrollable()
            .frame(height: listHeight)
            .bananaMenuFullWidth())
        }
    }

    public struct Detail: Identifiable {
        public let id: String
        public let title: String
        public var value: String? = nil
        public var color: Color? = nil
        public var monospacedTitle: Bool = false
        public var action: (() -> Void)? = nil

        public init(
            id: String,
            title: String,
            value: String? = nil,
            color: Color? = nil,
            monospacedTitle: Bool = false,
            action: (() -> Void)? = nil
        ) {
            self.id = id
            self.title = title
            self.value = value
            self.color = color
            self.monospacedTitle = monospacedTitle
            self.action = action
        }
    }

    #if os(iOS)
    private static let detailRowHeight: CGFloat = 36
    #else
    private static let detailRowHeight: CGFloat = 26
    #endif
    private static let detailFooterHeight: CGFloat = 22

    /// A list of labelled values, such as running processes. Long ones scroll.
    public static func details(title: String, _ details: [Detail], footer: String? = nil) -> BananaMenuPage {
        let footerSpace = footer == nil ? 0 : detailFooterHeight
        let listHeight = min(CGFloat(details.count) * detailRowHeight + footerSpace, 270)
        return BananaMenuPage(title: title, height: listHeight + 36) { accent, close in
            AnyView(ScrollView {
                VStack(spacing: 0) {
                    ForEach(details) { detail in
                        BananaMenuDetailRow(detail: detail, height: detailRowHeight, accent: accent) {
                            close()
                            detail.action?()
                        }
                    }
                    if let footer {
                        Text(footer)
                            .font(.bananaMenu(11))
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 8)
                            .frame(height: detailFooterHeight)
                    }
                }
                .padding(.horizontal, BananaMenuMetrics.inset)
            }
            .bouncesOnlyWhenScrollable()
            .frame(height: listHeight)
            .bananaMenuFullWidth())
        }
    }

    /// `height` is the content's height plus 36 for the title.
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
    @Environment(\.bananaSubmenu) private var submenu
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(sections: [BananaMenuSection], accent: Color, card: Color, close: @escaping () -> Void) {
        self.sections = sections
        self.accent = accent
        self.card = card
        self.close = close
    }

    public var body: some View {
        let shown = sections.filter { !$0.isEmpty }
        ForEach(shown.indices, id: \.self) { index in
            section(shown[index], id: "\(index)")
            if index < shown.count - 1, shown[index].hasDivider { BananaMenuDivider() }
        }
    }

    private func run(_ command: BananaMenuCommand, from source: String = "", symbol: String? = nil) {
        switch command {
        case .perform(let action):
            close()
            action()
        case .open(let next):
            withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 1)) {
                submenu?.wrappedValue = BananaSubmenu(source: source, symbol: symbol, page: next, close: close)
            }
        }
    }

    @ViewBuilder
    private func section(_ section: BananaMenuSection, id: String) -> some View {
        switch section {
        case .header(let header):
            BananaMenuHeaderView(header: header, accent: accent)
        case .meters(let items):
            BananaMenuMeters(meters: items)
        case .actions(let items):
            BananaMenuActions(actions: items.map { item in
                BananaMenuAction(title: item.title, symbol: item.symbol, value: item.value,
                                 destructive: item.destructive, enabled: item.enabled) {
                    run(.perform(item.action))
                }
            }, accent: accent)
        case .days(let title, let items):
            BananaMenuDays(title: title, choices: items, accent: accent, id: id) { run($0, from: $1, symbol: $2) }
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
                                    opensPage: item.command.page != nil, accent: accent) {
                    run(item.command, from: "\(id).\(index)", symbol: item.symbol)
                }
                    .bananaSubmenuSource("\(id).\(index)")
                    .disabled(!item.enabled)
                    .opacity(item.enabled ? 1 : 0.42)
            }
        }
    }
}

/// The days as plain dates in a row, so the menu shows where the item goes.
private struct BananaMenuDays: View {
    static let height: CGFloat = 82
    let title: String
    let choices: [BananaMenuChoice]
    let accent: Color
    let id: String
    /// The command, the button it came from, and that button's symbol.
    let run: (BananaMenuCommand, String, String?) -> Void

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
                    Button { run(pages[index].command, "\(id).\(index)", pages[index].symbol) } label: {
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
                    .bananaSubmenuSource("\(id).\(index)")
                }
            }
            .frame(height: 24)
            HStack(spacing: 4) {
                ForEach(days.indices, id: \.self) { index in
                    BananaMenuDayButton(choice: days[index], accent: accent) { run(days[index].command, "", nil) }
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

private struct BananaMenuHeaderView: View {
    let header: BananaMenuHeader
    let accent: Color
    @State private var isSubtitleHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            if let symbol = header.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 18, height: 17)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(header.title)
                    .font(.bananaMenu(12.5, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if header.hasSecondLine {
                    HStack(spacing: 6) {
                        if let subtitle = header.subtitle {
                            subtitleView(subtitle)
                        }
                        Spacer(minLength: 4)
                        if let badge = header.badge {
                            let badgeTint = header.badgeColor ?? accent
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(badgeTint)
                                    .frame(width: 5.5, height: 5.5)
                                Text(badge)
                                    .font(.bananaMenu(10.5, weight: .semibold))
                                    .foregroundStyle(badgeTint)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(badgeTint.opacity(0.14), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: header.height, maxHeight: header.height, alignment: .leading)
    }

    @ViewBuilder
    private func subtitleView(_ text: String) -> some View {
        let label = Text(text)
            .font(header.monospacedSubtitle ? .system(size: 11, design: .monospaced) : .bananaMenu(11.5))
            .foregroundStyle(isSubtitleHovered ? Color.primary : Color.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
        if let action = header.subtitleAction {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .onHover { isSubtitleHovered = $0 }
        } else {
            label
        }
    }
}

private struct BananaMenuMeters: View {
    static let rowHeight: CGFloat = 30
    static let rowSpacing: CGFloat = 8
    static let verticalPadding: CGFloat = 2

    static func height(for meters: [BananaMenuMeter]) -> CGFloat {
        guard !meters.isEmpty else { return 0 }
        return CGFloat(meters.count) * rowHeight + CGFloat(meters.count - 1) * rowSpacing + verticalPadding * 2
    }

    let meters: [BananaMenuMeter]

    var body: some View {
        VStack(spacing: Self.rowSpacing) {
            ForEach(meters.indices, id: \.self) { index in
                let meter = meters[index]
                VStack(spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(meter.title)
                            .font(.bananaMenu(11.5, weight: .semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        if let detail = meter.detail {
                            Text(detail)
                                .font(.bananaMenu(11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Text(meter.value)
                            .font(.bananaMenu(11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(meter.tint ?? Color.primary)
                            .lineLimit(1)
                    }
                    GeometryReader { proxy in
                        let clamped = min(1, max(0, meter.progress))
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.10))
                            Capsule()
                                .fill(meter.tint ?? Color.primary.opacity(0.82))
                                .frame(width: clamped > 0 ? max(4.5, proxy.size.width * clamped) : 0)
                        }
                    }
                    .frame(height: 4.5)
                }
                .frame(height: Self.rowHeight, alignment: .center)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(meter.title)
                .accessibilityValue(meter.detail.map { "\(meter.value), \($0)" } ?? meter.value)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, Self.verticalPadding)
    }
}

private struct BananaMenuDetailRow: View {
    let detail: BananaMenuPage.Detail
    let height: CGFloat
    let accent: Color
    let onTap: () -> Void

    var body: some View {
        let rowContent = HStack(spacing: 9) {
            if let color = detail.color {
                Circle()
                    .fill(color)
                    .frame(width: 7.5, height: 7.5)
                    .frame(width: 18)
            }
            Text(detail.title)
                .font(detail.monospacedTitle ? .system(size: 11.5, weight: .medium, design: .monospaced) : .bananaMenu(12, weight: .medium))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
            Spacer(minLength: 6)
            if let value = detail.value {
                Text(value)
                    .font(.bananaMenu(11.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: height)
        .contentShape(Rectangle())

        if detail.action != nil {
            Button(action: onTap) { rowContent }
                .buttonStyle(BananaMenuRowStyle(tint: accent, reachesEdges: true))
                .bananaMenuFullWidth()
        } else {
            rowContent
        }
    }
}
