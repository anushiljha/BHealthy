import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The last four weeks as a row of days, today at the right end, to log something
/// for the day it happened. A dot marks the days that already have something.
struct DayStrip: View {
    @Binding var day: Day
    let today: Day
    let marked: Set<Day>
    /// What a dot stands for, for VoiceOver: "has a workout".
    let markName: String

    private static let daysBack = 28

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.xs) {
                ForEach(-Self.daysBack...0, id: \.self) { offset in
                    chip(today.adding(days: offset))
                }
            }
            .padding(.horizontal, Space.inset)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(.trailing)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Day")
    }

    private func chip(_ shown: Day) -> some View {
        let isPicked = shown == day
        return Button {
            day = shown
        } label: {
            VStack(spacing: Space.xxs) {
                Text(shown == today ? "Today" : shown.date.formatted(.dateTime.weekday(.abbreviated)))
                    .typeStyle(TypeScale.caption)
                    .foregroundStyle(isPicked ? Color.accentText : Color.inkSoft)
                Text(shown.date.formatted(.dateTime.day()))
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(isPicked ? Color.accentText : Color.ink)
                Circle()
                    .fill(marked.contains(shown) ? Color.accent : Color.clear)
                    .frame(width: Sizes.dayDot, height: Sizes.dayDot)
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Space.xs)
            .padding(.vertical, Space.s)
            .frame(minWidth: Sizes.dayChip)
            .background(
                isPicked ? Color.accentSoft : Color.field,
                in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityLabel(shown.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(marked.contains(shown) ? markName : "")
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
