import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The braid: each superset's medallion with its exercises named either side,
/// then a row per set, alternating sides as a superset alternates. The open
/// set's row becomes its band. The ribbon is `accent` through what's logged
/// and `track` after.
struct BraidView: View {
    let store: SessionStore
    let words: SessionWords

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Row: Identifiable {
        case medallion(block: Int)
        case set(SetPosition)
        case band(SetPosition)

        var id: String {
            switch self {
            case .medallion(let block): "block-\(block)"
            case .set(let position), .band(let position): Self.setID(position)
            }
        }

        static func setID(_ position: SetPosition) -> String {
            "set-\(position.block)-\(position.slot)-\(position.set)"
        }
    }

    private var rows: [Row] {
        var rows: [Row] = []
        var lastBlock: Int?
        for position in store.order {
            if position.block != lastBlock {
                rows.append(.medallion(block: position.block))
                lastBlock = position.block
            }
            rows.append(position == store.selected ? .band(position) : .set(position))
        }
        return rows
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { row in
                            rowView(row, width: width)
                                .id(row.id)
                        }
                    }
                    .padding(.top, Space.s)
                    .padding(.bottom, Space.xxxl)
                }
                .scrollIndicators(.hidden)
                .onChange(of: store.scrollRequest) {
                    let id = Row.setID(store.selected)
                    withAnimation(Motion.allowed(Motion.scrollToSet, reduceMotion: reduceMotion)) {
                        proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: Self.scrollAnchor))
                    }
                }
                .onAppear {
                    proxy.scrollTo(Row.setID(store.selected), anchor: UnitPoint(x: 0.5, y: Self.scrollAnchor))
                }
            }
        }
    }

    /// The open set settles about 150 pt from the top of the braid.
    private static let scrollAnchor = 0.2

    @ViewBuilder
    private func rowView(_ row: Row, width: CGFloat) -> some View {
        switch row {
        case .medallion(let block):
            MedallionRow(store: store, words: words, block: block, width: width)
        case .set(let position):
            SetRow(store: store, words: words, position: position, width: width)
        case .band(let position):
            SetBand(store: store, words: words, position: position)
                .background {
                    ZStack {
                        Rectangle().fill(.surface)
                        BandRibbon(passed: isPassed(position), logged: store.isLogged(position))
                    }
                }
        }
    }

    /// Whether the ribbon has reached `position`: every set before it is logged.
    private func isPassed(_ position: SetPosition) -> Bool {
        guard let frontier = store.frontier,
              let at = store.order.firstIndex(of: position),
              let reached = store.order.firstIndex(of: frontier)
        else { return true }
        return at <= reached
    }
}

// MARK: Rows

/// A superset's medallion on the ribbon, ringed by how much of it is logged,
/// with its exercises named either side.
private struct MedallionRow: View {
    let store: SessionStore
    let words: SessionWords
    let block: Int
    let width: CGFloat

    private var blockSlots: [SessionSlot] {
        store.slots.filter { $0.live.block == block }
    }

    /// The superset in progress, and the one after it, are drawn large.
    private var isNear: Bool {
        let current = store.frontier?.block ?? store.selected.block
        return block == current || block == current + 1
    }

    private var isActive: Bool {
        block == (store.frontier?.block ?? store.selected.block)
    }

    private var isReached: Bool {
        guard let first = store.order.first(where: { $0.block == block }) else { return false }
        return store.isLogged(first) || isActive
    }

    var body: some View {
        let size = isNear ? Sizes.medallion : Sizes.medallionLater
        let slots = blockSlots
        HStack(alignment: .center, spacing: Space.m) {
            names(slots.enumerated().filter { $0.offset % 2 == 0 }.map(\.element), alignment: .trailing)
            medallion(size: size)
            names(slots.enumerated().filter { $0.offset % 2 == 1 }.map(\.element), alignment: .leading)
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.l)
        .frame(width: width)
        .background {
            Rectangle()
                .fill(isReached ? Color.accent : Color.track)
                .frame(width: Sizes.ribbon)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(slots))
        .accessibilityAddTraits(.isHeader)
    }

    private func names(_ slots: [SessionSlot], alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: Space.s) {
            ForEach(slots, id: \.live.id) { slot in
                VStack(alignment: alignment, spacing: Space.xxs) {
                    Text(slot.tag)
                        .typeStyle(TypeScale.tag)
                        .foregroundStyle(isActive ? Color.accentText : Color.inkSoft)
                    Text(slot.exercise.name)
                        .typeStyle(TypeScale.callout.weighted(.bold))
                        .foregroundStyle(isActive ? Color.ink : Color.inkSoft)
                        .lineLimit(2)
                        .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
                    Text(words.target(slot.live.target))
                        .typeStyle(TypeScale.caption)
                        .foregroundStyle(.inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }

    private func medallion(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(.control)
            Circle().strokeBorder(.track, lineWidth: Sizes.ring)
            Circle()
                .inset(by: Sizes.ring / 2)
                .trim(from: 0, to: store.loggedFraction(ofBlock: block))
                .stroke(.accent, style: StrokeStyle(lineWidth: Sizes.ring, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(Workout.blockLetter(block))
                .typeStyle(isNear ? TypeScale.title : TypeScale.headline)
                .foregroundStyle(isActive ? Color.ink : Color.inkSoft)
        }
        .frame(width: size, height: size)
        .lift()
    }

    private func spoken(_ slots: [SessionSlot]) -> String {
        let kind = slots.count > 1 ? "Superset" : "Exercise"
        let names = slots.map { "\($0.tag) \($0.exercise.name), \(words.target($0.live.target))" }
        let done = Int((store.loggedFraction(ofBlock: block) * 100).rounded())
        return "\(kind) \(Workout.blockLetter(block)): " + names.joined(separator: "; ") + ", \(done)% done"
    }
}

/// One set on the braid: its island on the ribbon and its numbers beside it,
/// or under it at the largest text sizes.
private struct SetRow: View {
    let store: SessionStore
    let words: SessionWords
    let position: SetPosition
    let width: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let slot = store.slot(position) {
            content(slot)
        }
    }

    /// A superset alternates sides by slot; a single exercise by set.
    private var isLeft: Bool {
        let blockSize = store.slots.filter { $0.live.block == position.block }.count
        let turn = blockSize > 1 ? position.slot : position.set - 1
        return turn % 2 == 0
    }

    private func content(_ slot: SessionSlot) -> some View {
        let logged = store.loggedSet(position)
        let islandX = width / 2 + (isLeft ? -Sizes.islandOffset : Sizes.islandOffset)
        let height = logged?.drops.isEmpty == false ? Sizes.setRowWithDrops : Sizes.setRow
        let stacked = typeSize.isAccessibilitySize
        // The numbers sit beside the island, clear of the widest one.
        let edge = Island.maxWidth / 2 + Space.s
        let columnX = isLeft ? Space.inset : islandX + edge
        let columnWidth = max(0, isLeft ? islandX - edge - Space.inset : width - islandX - edge - Space.inset)
        let textY = Island.topY - TypeScale.body.lineHeight / 2

        return Button {
            store.open(position)
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    island(slot, logged: logged)
                        .frame(width: Island.canvasWidth, height: height)
                        .offset(x: islandX - Island.canvasWidth / 2)
                    if !stacked {
                        numbers(slot, logged: logged, alignment: isLeft ? .trailing : .leading)
                            .frame(width: columnWidth, alignment: isLeft ? .trailing : .leading)
                            .offset(x: columnX, y: textY)
                    }
                }
                .frame(width: width, height: height, alignment: .topLeading)
                if stacked {
                    numbers(slot, logged: logged, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, Space.inset)
                        .padding(.bottom, Space.m)
                }
            }
            .background {
                SetRibbon(islandX: islandX, islandY: Island.topY, passed: logged != nil)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(slot, logged: logged))
        .accessibilityHint(logged == nil ? "Opens this set to log it" : "Opens this set")
    }

    private func island(_ slot: SessionSlot, logged: LiveSet?) -> some View {
        IslandView(
            state: islandState(logged: logged),
            width: islandWidth(slot, logged: logged),
            seed: Island.seed(session: store.live.id, block: position.block, slot: position.slot, set: position.set),
            islets: islets(slot, logged: logged),
            trailsTrailing: isLeft,
            risesOnAppear: store.justLogged == position
        )
    }

    @ViewBuilder
    private func numbers(_ slot: SessionSlot, logged: LiveSet?, alignment: HorizontalAlignment) -> some View {
        let stacked = typeSize.isAccessibilitySize
        VStack(alignment: alignment, spacing: Space.xxs) {
            if let logged {
                let result = store.result(weight: logged.weight, count: logged.count, at: position)
                let failed = result?.isFailed ?? false
                Text(words.numbers(weight: logged.weight, count: logged.count, slot: slot))
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(failed ? Color.warn : Color.ink)
                let line = words.loggedLine(rir: logged.rir, short: result.flatMap { words.shortResult($0, slot: slot) })
                if !line.isEmpty {
                    Text(line)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(failed ? Color.warn : (result?.beatsLastTime == true ? Color.accentText : Color.inkSoft))
                }
                if !logged.drops.isEmpty {
                    Text(words.drops(logged.drops))
                        .typeStyle(TypeScale.caption)
                        .foregroundStyle(failed ? Color.warn : Color.inkSoft)
                }
            } else {
                let upNext = store.isUpNext(position)
                let last = store.lastTime(position)
                Text(last.map { words.numbers(weight: $0.weight, count: $0.count, slot: slot) } ?? words.target(slot.live.target))
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.inkSoft)
                Text(store.isSkipped(position) ? "skipped" : upNext ? "up next" : (last == nil ? "target" : "last time"))
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(upNext ? Color.accentText : Color.inkSoft)
            }
        }
        .multilineTextAlignment(stacked ? .center : (alignment == .trailing ? .trailing : .leading))
        .lineLimit(stacked ? nil : 1)
        .minimumScaleFactor(stacked ? 1 : 0.8)
    }

    private func islandState(logged: LiveSet?) -> IslandState {
        guard let logged else {
            return store.isUpNext(position) ? .upNext : .toCome
        }
        let result = store.result(weight: logged.weight, count: logged.count, at: position)
        if result?.isFailed == true { return .failed }
        return .logged(beat: result?.beatsLastTime ?? false)
    }

    private func islandWidth(_ slot: SessionSlot, logged: LiveSet?) -> Double {
        let reference = store.islandReference(slot)
        guard let logged else {
            // A set to come is drawn at last time's size, or the middle.
            guard let last = store.lastTime(position) else { return Island.widthAtLastTime }
            return Island.width(volume: slot.exercise.load.volume(weight: last.weight, count: last.count), reference: reference)
        }
        return Island.width(volume: slot.exercise.load.volume(weight: logged.weight, count: logged.count), reference: reference)
    }

    private func islets(_ slot: SessionSlot, logged: LiveSet?) -> [Islet] {
        guard let logged else { return [] }
        let reference = store.islandReference(slot)
        return logged.drops.enumerated().map { index, drop in
            Islet(
                width: Island.isletWidth(volume: slot.exercise.load.volume(weight: drop.weight, count: drop.count), reference: reference),
                seed: Island.seed(session: store.live.id, block: position.block, slot: position.slot, set: position.set, drop: index + 1)
            )
        }
    }

    private func spoken(_ slot: SessionSlot, logged: LiveSet?) -> String {
        if let logged {
            let result = store.result(weight: logged.weight, count: logged.count, at: position)
            return words.spoken(set: logged, result: result, slot: slot, number: position.set)
        }
        var text = "\(slot.tag) set \(position.set), \(store.isSkipped(position) ? "skipped" : "not done yet")"
        if let last = store.lastTime(position) {
            text += ", last time \(words.numbers(weight: last.weight, count: last.count, slot: slot))"
        }
        return text
    }
}

// MARK: The ribbon

/// The ribbon through a set's row: from the middle at the top, out to the
/// island, and back to the middle at the bottom.
private struct SetRibbon: View {
    let islandX: CGFloat
    let islandY: CGFloat
    let passed: Bool

    var body: some View {
        Canvas { context, size in
            let center = size.width / 2
            var path = Path()
            path.move(to: CGPoint(x: center, y: 0))
            path.addCurve(
                to: CGPoint(x: islandX, y: islandY),
                control1: CGPoint(x: center, y: islandY * 0.45),
                control2: CGPoint(x: islandX, y: islandY * 0.3)
            )
            path.addCurve(
                to: CGPoint(x: center, y: size.height),
                control1: CGPoint(x: islandX, y: size.height - 8),
                control2: CGPoint(x: center, y: size.height - 14)
            )
            context.stroke(
                path,
                with: .color(passed ? .accent : .track),
                style: StrokeStyle(lineWidth: Sizes.ribbon, lineCap: .round)
            )
        }
        .accessibilityHidden(true)
    }
}

/// The ribbon through the open band: out to its leading edge, down it, and
/// back to the middle at the bottom.
private struct BandRibbon: View {
    let passed: Bool
    let logged: Bool

    var body: some View {
        Canvas { context, size in
            let center = size.width / 2
            let rail = Sizes.bandRail
            var down = Path()
            down.move(to: CGPoint(x: center, y: 0))
            down.addCurve(to: CGPoint(x: rail, y: 26), control1: CGPoint(x: center, y: 14), control2: CGPoint(x: rail, y: 8))
            down.addLine(to: CGPoint(x: rail, y: max(26, size.height - 34)))
            var back = Path()
            back.move(to: CGPoint(x: rail, y: max(26, size.height - 34)))
            back.addCurve(
                to: CGPoint(x: center, y: size.height),
                control1: CGPoint(x: rail, y: size.height - 12),
                control2: CGPoint(x: center, y: size.height - 20)
            )
            let style = StrokeStyle(lineWidth: Sizes.ribbon, lineCap: .round)
            context.stroke(down, with: .color(passed ? .accent : .track), style: style)
            context.stroke(back, with: .color(logged ? .accent : .track), style: style)
        }
        .accessibilityHidden(true)
    }
}
