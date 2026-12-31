import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Every exercise as a tile, two to a row under its workout. The rotation's workouts
/// are open; the rest wait folded in one line each.
struct ExerciseTiles: View {
    let groups: [ExerciseGroup]
    let program: Program
    let phase: Phase
    /// The ones you've done that the plan has lost.
    let dropped: [Exercise]
    let words: TrainWords
    let open: (HistoryLink) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The folded groups opened, by name.
    @State private var unfolded: Set<String> = []

    /// One line of the list. They're all in one row of views, each with a name of its
    /// own: the list is drawn as it scrolls, and lines named alike would swap places.
    private enum Line: Identifiable {
        case title(workout: String)
        case fold(name: String, count: Int)
        case tiles([ExerciseRow])

        var id: String {
            switch self {
            case .title(let workout): "title \(workout)"
            case .fold(let name, _): "fold \(name)"
            // An exercise is in the list once.
            case .tiles(let rows): "tiles \(rows.first?.exercise ?? "")"
            }
        }
    }

    /// Two tiles to a line, or one at the accessibility text sizes.
    private var lines: [Line] {
        let across = typeSize.isAccessibilitySize ? 1 : 2
        return groups.flatMap { group -> [Line] in
            let tiles = stride(from: 0, to: group.rows.count, by: across).map { start in
                Line.tiles(Array(group.rows[start..<min(start + across, group.rows.count)]))
            }
            if let workout = group.workout, phase.rotation.contains(workout) {
                return [.title(workout: workout)] + tiles
            }
            let name = group.workout.map(self.name) ?? "No longer in your plan"
            return [.fold(name: name, count: group.rows.count)] + (unfolded.contains(name) ? tiles : [])
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.m) {
                ForEach(lines) { line in
                    switch line {
                    case .title(let workout): title(workout)
                    case .fold(let name, let count): fold(name, count: count)
                    case .tiles(let rows): tiles(rows)
                    }
                }
            }
            .padding(.horizontal, Space.inset)
            .padding(.bottom, Space.xl)
        }
        .catBehindPage()
    }

    private func name(_ workout: String) -> String {
        program.workout(workout)?.name ?? workout
    }

    // MARK: A group

    private func title(_ workout: String) -> some View {
        HStack(spacing: Space.m) {
            Text(program.workout(workout)?.letter ?? "?")
                .typeStyle(TypeScale.body)
                .frame(minWidth: Sizes.letterMedallion, minHeight: Sizes.letterMedallion)
                .background(.surface, in: Circle())
                .overlay { Circle().strokeBorder(.accent, lineWidth: Sizes.buttonRing) }
                .accessibilityHidden(true)
            Text(name(workout))
                .typeStyle(TypeScale.headline)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, Space.s)
    }

    private func fold(_ name: String, count: Int) -> some View {
        let isOpen = unfolded.contains(name)
        return Button {
            withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) {
                if isOpen { unfolded.remove(name) } else { unfolded.insert(name) }
            }
        } label: {
            HStack(spacing: Space.s) {
                Text(name)
                    .typeStyle(TypeScale.body)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(count)")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                Icon.more.image()
                    .resizable()
                    .frame(width: Space.l, height: Space.l)
                    .foregroundStyle(.inkSoft)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .frame(minHeight: Sizes.mainButton)
            .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityLabel("\(name), \(counted(count, "exercise", "exercises"))")
        .accessibilityValue(isOpen ? "Open" : "Folded")
    }

    /// Side by side, as high as the higher one. One left over keeps to its half.
    private func tiles(_ rows: [ExerciseRow]) -> some View {
        HStack(spacing: Space.m) {
            ForEach(rows, id: \.exercise) { tile($0) }
            if rows.count == 1, !typeSize.isAccessibilitySize { Color.clear }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func tile(_ row: ExerciseRow) -> some View {
        if let exercise = program.exercise(row.exercise) ?? dropped.first(where: { $0.id == row.exercise }) {
            Button {
                open(HistoryLink(exercise: exercise, target: row.target))
            } label: {
                LiftTile(row: row, exercise: exercise, words: words)
            }
            .buttonStyle(JellyButtonStyle())
            .accessibilityLabel(words.spoken(row))
            .accessibilityHint("Opens its history")
        }
    }
}

/// One exercise: the plate, dumbbell or pin you load, at the top of the steps its
/// weight has climbed. With no weight it's a paw print that climbs in its counts.
struct LiftTile: View {
    let row: ExerciseRow
    let exercise: Exercise
    let words: TrainWords

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Everything on the tile grows for the accessibility text sizes, where it has a
    /// row to itself.
    private var scale: Double { typeSize.isAccessibilitySize ? 1.5 : 1 }
    private var isDone: Bool { row.latest != nil }

    var body: some View {
        Text(row.name)
            .typeStyle(TypeScale.callout.weighted(.bold))
            .foregroundStyle(isDone ? .ink : .inkSoft)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Beside the weight, and over the stairs.
            .padding(.leading, Space.m)
            .padding(.trailing, ClimbTile.landing * scale - Space.xs)
            .padding(.top, Space.m)
            .padding(.bottom, ClimbTile.stairs * scale)
            .frame(maxWidth: .infinity, minHeight: Sizes.liftTile * scale, maxHeight: .infinity, alignment: .top)
            .background {
                GeometryReader { proxy in
                    let size = proxy.size
                    ground(ClimbTile(steps: row.steps, width: size.width, height: size.height, scale: scale))
                }
            }
            .background { if isDone { Color.climbTile } }
            .clipShape(outline)
            .overlay {
                if !isDone { outline.strokeBorder(.track, lineWidth: Space.xxs) }
            }
            .contentShape(outline)
    }

    private var outline: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
    }

    private func ground(_ tile: ClimbTile) -> some View {
        let size = Sizes.liftTileLoad * scale
        let load = tile.load(size: size)
        return ZStack(alignment: .bottomTrailing) {
            if isDone {
                Stairs(tile: tile)
                    .fill(.climbHill)
                    .stroke(.climbHill, style: StrokeStyle(lineWidth: 5, lineJoin: .round))
            }
            Color.clear
            if let gain = words.gain(row) {
                Text(gain)
                    .typeStyle(TypeScale.callout.weighted(.heavy))
                    .foregroundStyle(.climbGain)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: ClimbTile.landing * scale - Space.m, alignment: .trailing)
                    .padding(.trailing, Space.m)
                    .padding(.bottom, Space.s)
            }
            TileLoad(row: row, exercise: exercise, size: size)
                .position(x: load.x, y: load.y)
        }
    }
}

/// The staircase, filled down past the tile's edges.
nonisolated private struct Stairs: Shape {
    let tile: ClimbTile

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let past = 5.0
        path.move(to: CGPoint(x: -past, y: tile.height + past))
        path.addLine(to: CGPoint(x: -past, y: tile.treads[0].top))
        for (tread, next) in zip(tile.treads, tile.treads.dropFirst()) {
            path.addLine(to: CGPoint(x: next.left, y: tread.top))
            path.addLine(to: CGPoint(x: next.left, y: next.top))
        }
        path.addLine(to: CGPoint(x: tile.width + past, y: tile.landingTop))
        path.addLine(to: CGPoint(x: tile.width + past, y: tile.height + past))
        path.closeSubpath()
        return path
    }
}

/// What you load, with its number on it, or a paw print with the final set's count.
/// Dotted for a lift not done yet.
private struct TileLoad: View {
    let row: ExerciseRow
    let exercise: Exercise
    let size: Double

    private var isPaw: Bool { row.history.isUnloaded }
    private var drawing: WeightDrawing { WeightDrawing(exercise, loadedWith: row.history.loadedWith) }

    var body: some View {
        ZStack {
            if let latest = row.latest {
                if isPaw {
                    PawShape().fill(.paw)
                    number("\(latest.finalCount)", TypeScale.headline, .onPaw, room: 0.5)
                        // On the pad, under the toes.
                        .offset(y: 0.17 * size)
                } else {
                    WeightPicture(drawing: drawing, size: size)
                    // The pinned weight is only a third as high as a plate.
                    number(
                        pounds(latest.weight), drawing == .pin ? TypeScale.headline : TypeScale.timer, .onIron,
                        room: drawing == .pin ? 0.72 : 0.78
                    )
                }
            } else {
                let dots = StrokeStyle(lineWidth: Space.xxs, lineCap: .round, dash: [0, 5.5])
                if isPaw {
                    PawShape().stroke(.track, style: dots)
                } else {
                    WeightOutline(drawing: drawing).stroke(.track, style: dots)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private func number(_ text: String, _ style: TypeToken, _ color: Color, room: Double) -> some View {
        Text(text)
            .typeStyle(style)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(width: room * size)
    }
}

nonisolated private struct PawShape: Shape {
    func path(in rect: CGRect) -> Path {
        PawPrint.path(side: min(rect.width, rect.height), around: CGPoint(x: rect.midX, y: rect.midY))
    }
}
