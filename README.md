# BananaUI

바나나 앱들이 함께 쓰는 SwiftUI 부품입니다. 컨텍스트 메뉴, 드랍다운 메뉴, 노치 아일랜드를 제공합니다. 두 앱 이상이 실제로 쓰는 것만 넣습니다.

- macOS 13, iOS 17 이상. macOS·iOS 26부터는 Liquid Glass, 그 전에는 그림자 있는 카드로 그립니다.
- 우클릭 처리(`bananaContextMenu`, `bananaContextMenuHost`)와 노치 아일랜드는 macOS 전용입니다.
- 문구, 글꼴, 색, 메뉴 항목은 앱이 정합니다. 패키지에는 번역이 없습니다.

## 앱에 넣기

Xcode에서 `https://github.com/howon-kim/BananaUI.git`을 추가하고 버전은 "Up to Next Minor"로 둡니다.

앱이 시작할 때 한 번, 첫 창이 뜨기 전에 글꼴과 색을 넘깁니다.

```swift
import BananaUI

BananaMenuTheme.current = BananaMenuTheme(
    font: { size, weight in .instrument(size, weight: weight) },
    moreLabel: String(localized: "More"),
    backLabel: String(localized: "Back")
)
```

## 우클릭 메뉴

창 내용에 호스트를 한 번 두고, 행마다 메뉴를 붙입니다.

```swift
List { … }
    .bananaContextMenuHost()

RowView(item)
    .bananaContextMenu(accent: accent, sections: {
        [
            .days(title: "미루기", [
                .init(title: "내일", number: "25", caption: "금", command: .perform { move(to: tomorrow) }),
                .init(title: "날짜 선택", command: .open(datePage))
            ]),
            .rows([.init(title: "별도 창에서 열기", symbol: "macwindow", command: .perform(open))]),
            .actions([.init(title: "삭제", symbol: "trash", destructive: true, action: delete)])
        ]
    })
```

호스트가 없으면 같은 메뉴가 팝오버로 열립니다.

## 드랍다운 메뉴

버튼이나 상단 상태 막대를 좌클릭해 아래(공간이 없으면 위)로 여는 메뉴입니다. `.bananaContextMenuHost()` 안에 두면 같은 유리판 오버레이로 열리고, 호스트가 없으면 팝오버로 열립니다.

```swift
BananaDropdownMenu(accent: accent, width: 276, alignment: .trailing, sections: {
    [
        .header(.init(
            title: session.title,
            subtitle: session.directory,
            symbol: "sparkle",
            badge: "running",
            badgeColor: .green,
            monospacedSubtitle: true,
            subtitleAction: copyPath
        )),
        .meters([
            .init(title: "5-hour", detail: "1h 39m 후 초기화", value: "29%", progress: 0.29, tint: accent),
            .init(title: "Weekly", detail: "6d 4h 후 초기화", value: "89%", progress: 0.89)
        ]),
        .rows([
            .init(title: "프로세스", symbol: "cpu", value: "14% · 331 MB", command: .open(.details(
                title: "프로세스 (10)",
                processes.map { .init(id: $0.id, title: $0.name, value: $0.summary, color: $0.dot, monospacedTitle: true) },
                footer: "+ 6 idle"
            ))),
            .init(title: "작업 경로 복사", symbol: "doc.on.doc", value: "⌘C", command: .perform(copyPath))
        ]),
        .actions([.init(title: "세션 종료", symbol: "xmark.circle", destructive: true, action: close)])
    ]
}) { isOpen in
    MetricsStrip(isHighlighted: isOpen)
}
```

## "…" 메뉴

```swift
BananaContextMenu(accent: accent, card: card) {
    BananaMenuRowButton(title: "페이지 편집", symbol: "square.on.square", accent: accent, action: edit)
    BananaMenuDivider()
    BananaMenuRowButton(title: "설정…", symbol: "gearshape", accent: accent, action: settings)
}
```

위치는 `BananaMenuPlacement.resolve`가 창 안에 맞추고, 바깥 클릭은 `BananaMenuBackdrop`이 닫습니다.

메뉴를 앱이 만든 창에 띄울 때는 창 높이를 `BananaMenuSection.unfoldedHeight(for:)`까지 잡고 내용에 `.bananaMenuBounds()`를 붙입니다. 그래야 하위 메뉴가 누른 줄 아래로 펼쳐집니다.

## 노치 아일랜드

노치에 붙은 막대가 마우스를 올리면 카드로 열립니다. 노치가 없는 화면에서는 위쪽 가운데에 짧은 막대로 나옵니다. 창, 유리 배경, 여닫는 움직임, 하단 버튼은 패키지가 맡고, 카드 내용과 언제 띄우고 닫을지는 앱이 정합니다.

```swift
let panel = BananaIslandPanel() // 화면마다 하나
let geometry = BananaIslandGeometry(
    rest: .bar(showsLine: true), notch: screen.bananaNotchSize,
    cardWidth: BananaIslandMetrics.cardWidth, screenWidth: screen.frame.width,
    valueHeight: BananaIslandMetrics.valueHeight(lines: [titleBlockHeight])
)
let view = BananaIslandView(state: panel.state, geometry: geometry, expansionChanged: { [weak panel] in
    panel?.requestExpansion($0, animated: $1)
}) {
    BananaIslandLine(fraction: remaining, color: accent) // 닫힌 막대
} card: {
    VStack(spacing: 0) {
        BananaIslandTitleBlock(title: title, accent: accent) { Text(detail) }
            .frame(height: geometry.valueHeight)
        BananaIslandFooter([
            .init(title: "열기", symbol: "calendar", role: .primary, action: open),
            .init(title: "닫기", symbol: "xmark", action: close)
        ])
        .frame(height: BananaIslandMetrics.trayHeight, alignment: .bottom)
    }
    .padding(.horizontal, BananaIslandMetrics.horizontalPadding)
} ears: {
    EmptyView() // 노치 양옆
}
panel.present(view, geometry: geometry, on: screen)
```

- 카드 높이는 띄우기 전에 `valueHeight`로 정합니다. 뜬 뒤에 창 크기가 바뀌면 깜빡입니다.
- 글꼴이 메뉴와 다르면 `BananaIslandTheme.current`에 넘깁니다.
- 아일랜드 안의 호버는 `.onHover` 대신 `BananaHoverTracker`를 씁니다. 포커스를 받지 않는 창이라 `.onHover`가 반응하지 않을 수 있습니다.

## 디자인 규칙

- 하위 메뉴(`.open`)는 누른 줄에서 두 번째 유리판으로 펼쳐집니다. 그 줄이 제목이 되고 뒤 메뉴는 흐려집니다. 제목이나 뒤 메뉴를 누르면 돌아갑니다.
- 메뉴는 한 장입니다. 폭 252, 모서리 20, 안쪽 여백 10, 줄 높이 30(iOS 44)입니다.
- 성격이 다른 묶음 사이에만 선을 긋습니다. 삭제는 항상 맨 아래, 선 아래에 둡니다.
- 날짜는 숫자와 짧은 요일로 씁니다. "Next week" 같은 긴 이름은 `title`에 넣어 설명과 VoiceOver에만 씁니다.
- 날짜를 고르는 화면처럼 더 들어가는 항목은 제목 줄 오른쪽이나 `›`가 있는 줄로 둡니다.

## 고치고 배포하기

1. 고친 뒤 `swift test`를 돌립니다.
2. 앱에서 먼저 보려면 Xcode에 이 폴더를 끌어다 놓습니다. 원격 대신 로컬 코드로 빌드됩니다.
3. 커밋하고 버전 태그를 올린 다음 각 앱에서 패키지를 업데이트합니다. 1.0 전에는 API가 바뀌면 가운데 숫자를 올립니다.
