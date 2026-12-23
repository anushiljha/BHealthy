#if canImport(UIKit)
import DesignTokens
import SwiftUI

/// The switch from the Today wireframe: a `field` track holding the options
/// side by side, and a `control` pill that glides to the one picked. The gym
/// switch is the first; Train's Exercises and Sessions switch is drawn the same.
///
/// The pill moves the moment it's tapped, then `onSelect` reports the pick;
/// a new `selection` from outside moves it too. `track` is for a switch that
/// isn't on a card: straight on the page, or on the sky.
public struct SegmentedSwitch<Option: Hashable>: View {
    private let selection: Option
    private let options: [Option]
    private let title: (Option) -> String
    private let onSelect: (Option) -> Void
    private let accessibilityName: String
    private let track: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill
    @State private var shown: Option

    public init(
        _ accessibilityName: String,
        selection: Option,
        options: [Option],
        title: @escaping (Option) -> String,
        track: Color = .field,
        onSelect: @escaping (Option) -> Void
    ) {
        self.selection = selection
        self.options = options
        self.title = title
        self.onSelect = onSelect
        self.accessibilityName = accessibilityName
        self.track = track
        _shown = State(initialValue: selection)
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let isPicked = option == shown
                Button {
                    guard option != shown else { return }
                    withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) {
                        shown = option
                    }
                    onSelect(option)
                } label: {
                    Text(title(option))
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(isPicked ? Color.ink : Color.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if isPicked {
                                Capsule()
                                    .fill(.control)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isPicked ? .isSelected : [])
            }
        }
        .padding(Sizes.switchInset)
        .frame(height: Sizes.switchHeight)
        .background(track, in: Capsule())
        .onChange(of: selection) { _, newSelection in
            withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) {
                shown = newSelection
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityName)
    }
}
#endif
