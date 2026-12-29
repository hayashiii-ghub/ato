import SwiftUI

package struct UsageListWidget: View {
    private let snapshot: UsageSnapshot
    private let date: Date

    package init(snapshot: UsageSnapshot, date: Date) {
        self.snapshot = snapshot
        self.date = date
    }

    package var body: some View {
        let table = UsageTable(snapshot: snapshot, date: date)
        GeometryReader { frame in
            VStack(spacing: 0) {
                ForEach(snapshot.ringOrder) { service in
                    if service != snapshot.ringOrder.first { Divider() }
                    table.summary(snapshot.usage(for: service), at: date,
                                  columnWidth: min(84, frame.size.width * 0.23), isWidget: true)
                        .frame(maxHeight: .infinity)
                        .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        }
    }
}
