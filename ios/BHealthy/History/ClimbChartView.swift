import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The whole climb in one chart: stairs that rise when the weight does, a bead
/// per session filled by its final set, and a callout for the one you tap.
struct ClimbChartView: View {
    let model: HistoryModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil until a bead is tapped: the latest session.
    @State private var tapped: Int?
    @State private var pops = 0
    @State private var isDrawn = false
    @State private var isBreathing = false
    @State private var calloutSize = CGSize.zero

    private var words: HistoryWords { HistoryWords(model: model) }

    private var picked: Int {
        min(tapped ?? .max, model.entries.count - 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let chart = model.chart(width: proxy.size.width)
            ZStack(alignment: .topLeading) {
                stairs(chart)
                labels(chart)
                if model.history.next != nil {
                    nextBead(chart)
                }
                beads(chart)
                callout(chart)
            }
        }
        .frame(height: ClimbChart.height)
        // The labels share a fixed drawing; every number is also in Recent.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(words.chartSummary)
        .onAppear {
            isDrawn = true
            isBreathing = true
        }
        .onDisappear { isBreathing = false }
    }

    // MARK: Stairs

    @ViewBuilder
    private func stairs(_ chart: ClimbChart) -> some View {
        Path(chart.fill)
            .fill(.accentWash)
            .opacity(isDrawn ? 1 : 0)
            .offset(y: isDrawn ? 0 : Motion.climbFillRise)
            .animation(Motion.allowed(Motion.climbFill, reduceMotion: reduceMotion), value: isDrawn)
        if model.history.next != nil {
            Path(chart.nextStep)
                .stroke(.accent, style: StrokeStyle(
                    lineWidth: chart.nextWidth, lineCap: .round, lineJoin: .round,
                    dash: ClimbChart.nextDash.map { CGFloat($0) }
                ))
        }
        ForEach(chart.stems.indices, id: \.self) { index in
            Path { path in
                path.addLines(chart.stems[index].map { CGPoint(x: $0.x, y: $0.y) })
            }
            .stroke(.track, style: StrokeStyle(
                lineWidth: Sizes.historyBeadRing, lineCap: .round, dash: ClimbChart.stemDash.map { CGFloat($0) }
            ))
        }
        Path(chart.line)
            .trim(from: 0, to: isDrawn ? 1 : 0)
            .stroke(.accent, style: StrokeStyle(lineWidth: chart.lineWidth, lineCap: .round, lineJoin: .round))
            .animation(Motion.allowed(Motion.climbDraw, reduceMotion: reduceMotion), value: isDrawn)
    }

    // MARK: Labels

    /// Where it started, where it is now and next time, and the months.
    @ViewBuilder
    private func labels(_ chart: ClimbChart) -> some View {
        Group {
            if !model.history.isUnloaded {
                if let place = chart.startLabel, let first = model.history.climb.first {
                    label(pounds(first.weight), at: place, color: .inkSoft)
                }
                if let place = chart.nowLabel, let last = model.history.climb.last {
                    label("\(pounds(last.weight)) now", at: place, color: .ink)
                }
                if let next = model.history.next?.weight {
                    label("\(pounds(next)) \(chart.isLevel ? "now and next" : "next")", at: chart.nextLabel, color: .accentText)
                }
            }
            ForEach(chart.monthMarks(model.entries.map { $0.day.year * 12 + $0.day.month }), id: \.session) { mark in
                Text(model.entries[mark.session].day.date.formatted(.dateTime.month(.abbreviated)))
                    .typeStyle(TypeScale.micro)
                    .foregroundStyle(.inkSoft)
                    .fixedSize()
                    .offset(x: mark.x, y: ClimbChart.monthsTop)
            }
        }
        .accessibilityHidden(true)
    }

    private func label(_ text: String, at place: ClimbChart.Label, color: Color) -> some View {
        Text(text)
            .typeStyle(TypeScale.caption.weighted(.heavy))
            .foregroundStyle(color)
            .fixedSize()
            .frame(width: 0, height: ClimbChart.labelHeight, alignment: place.edge == .leading ? .leading : .trailing)
            .offset(x: place.x, y: place.top)
    }

    // MARK: Beads

    private func nextBead(_ chart: ClimbChart) -> some View {
        HistoryBead(look: .next, size: chart.beadSize)
            .background {
                if !reduceMotion {
                    Circle()
                        .stroke(.accent, lineWidth: Sizes.historyBeadRing)
                        .scaleEffect(isBreathing ? Motion.breatheScale : 1)
                        .opacity(isBreathing ? 0 : Motion.breatheOpacity)
                        // On the ring alone, so the loop never carries the chart's
                        // own layout with it.
                        .animation(Motion.breathe, value: isBreathing)
                }
            }
            .position(x: chart.nextBead.x, y: chart.nextBead.y)
            .accessibilityHidden(true)
    }

    private func beads(_ chart: ClimbChart) -> some View {
        let column = min(chart.spacing, Sizes.touch)
        return ForEach(model.entries.indices, id: \.self) { index in
            let entry = model.entries[index]
            Button {
                tapped = index
                if !reduceMotion { pops += 1 }
            } label: {
                HistoryBead(
                    look: HistoryBead.look(of: entry), size: chart.beadSize, isPicked: index == picked
                )
            }
            .buttonStyle(BeadColumnButtonStyle(y: chart.beads[index].y))
            .frame(width: column, height: ClimbChart.height)
            .offset(x: chart.beads[index].x - column / 2)
            .accessibilityLabel(words.spoken(entry))
            .accessibilityAddTraits(index == picked ? .isSelected : [])
        }
    }

    // MARK: Callout

    private func callout(_ chart: ClimbChart) -> some View {
        let entry = model.entries[picked]
        let origin = chart.calloutOrigin(for: picked, width: calloutSize.width, height: calloutSize.height)
        return VStack(alignment: .leading, spacing: 0) {
            Text(words.calloutTitle(entry))
                .typeStyle(TypeScale.caption.weighted(.heavy))
            HStack(spacing: Space.m) {
                Text(words.sets(entry))
                if let remark = words.remark(entry) {
                    Text(remark)
                }
            }
            .typeStyle(TypeScale.caption)
        }
        .foregroundStyle(.inkOnFill)
        .lineLimit(1)
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(.ink, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
        .fixedSize()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { calloutSize = $0 }
        .lift()
        .keyframeAnimator(initialValue: Pop(), trigger: pops) { view, pop in
            view.scaleEffect(pop.scale).opacity(pop.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                MoveKeyframe(Motion.calloutPopScale)
                SpringKeyframe(1, duration: Motion.calloutPopDuration, spring: .bouncy)
            }
            KeyframeTrack(\.opacity) {
                MoveKeyframe(0)
                LinearKeyframe(1, duration: Motion.calloutPopDuration / 2)
            }
        }
        // Unplaced until it has been measured once.
        .opacity(calloutSize == .zero ? 0 : 1)
        .offset(x: origin.x, y: origin.y)
        .allowsHitTesting(false)
        // The bead's own label says all of this.
        .accessibilityHidden(true)
        .onChange(of: tapped) {
            AccessibilityNotification.Announcement(words.spoken(model.entries[picked])).post()
        }
    }

    nonisolated private struct Pop {
        var scale = 1.0
        var opacity = 1.0
    }
}

private extension Path {
    init(_ pieces: [ClimbChart.Piece]) {
        self.init()
        for piece in pieces {
            switch piece {
            case .move(let point): move(to: CGPoint(x: point.x, y: point.y))
            case .line(let point): addLine(to: CGPoint(x: point.x, y: point.y))
            case .curve(let point, let control):
                addQuadCurve(to: CGPoint(x: point.x, y: point.y), control: CGPoint(x: control.x, y: control.y))
            }
        }
    }
}
