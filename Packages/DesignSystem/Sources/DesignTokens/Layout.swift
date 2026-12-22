/// Spacing in points: a 4-point base, plus 2 for hairline gaps between stacked
/// lines of text and 20 for the screen's side margins.
public enum Space {
    public static let xxs = 2.0
    public static let xs = 4.0
    public static let s = 8.0
    public static let m = 12.0
    public static let l = 16.0
    public static let inset = 20.0
    public static let xl = 24.0
    public static let xxl = 32.0
    public static let xxxl = 48.0

    public static let all: [(name: String, points: Double)] = [
        ("xxs", xxs), ("xs", xs), ("s", s), ("m", m), ("l", l),
        ("inset", inset), ("xl", xl), ("xxl", xxl), ("xxxl", xxxl),
    ]
}

/// Corner radii in points, drawn with Apple's continuous curve. Pills and bars
/// use a capsule, whose radius is half their height.
public enum Radius {
    public static let field = 12.0
    public static let card = 24.0
    public static let button = 22.0
    /// The sheet over Home's scene.
    public static let sheet = 32.0
}

/// Fixed sizes in points.
public enum Sizes {
    /// The smallest tap target, invisible padding included.
    public static let touch = 44.0
    public static let mainButton = 60.0
    public static let secondaryButton = 52.0
    public static let smallButton = 44.0
    public static let restBar = 52.0
    /// The gap between the rest bar and the main button.
    public static let restBarGap = 10.0
    public static let ribbon = 7.0
    /// Line width of every ring: medallions and the rest timer.
    public static let ring = 4.0
    public static let bead = 14.0
    public static let beadEditing = 20.0
    public static let medallion = 64.0
    public static let medallionLater = 52.0
    public static let ruler = 48.0
    /// Points per step on the ruler, whatever the step.
    public static let rulerStep = 12.0
    /// A ruler tick that carries a label, a tick between labels, and their width.
    public static let rulerTickMajor = 24.0
    public static let rulerTickMinor = 12.0
    public static let rulerTickWidth = 2.0
    /// The ruler's fixed marker is 3 wide and as tall as a labelled tick.
    public static let rulerMarkerWidth = 3.0
    /// Points per rep on the reps ruler.
    public static let rulerStepReps = 24.0
    /// The target zone's line over the ticks, and last time's notch above it.
    public static let rulerZone = 3.0
    public static let rulerNotch = 8.0
    /// A set's row on the braid, and the taller row of a set with drops.
    public static let setRow = 56.0
    public static let setRowWithDrops = 82.0
    /// How far a set's island sits from the ribbon's middle, either side.
    public static let islandOffset = 53.0
    /// The ring on the rest bar that drains.
    public static let restRing = 36.0
    /// The bottom bar fades from `page` to clear over this height.
    public static let bottomFade = 14.0
    /// Where the ribbon runs down the open band's leading edge.
    public static let bandRail = 22.0
    /// A two-way switch, such as the gym switch, and the inset of its sliding pill.
    public static let switchHeight = 44.0
    public static let switchInset = 4.0
    /// The width of a switch between two short units, lb and kg.
    public static let unitSwitch = 112.0
    /// The preview braid on Today: a row per superset, its medallion, and the
    /// ribbon through them.
    public static let previewRow = 44.0
    public static let previewMedallion = 32.0
    public static let previewRibbon = 5.0
    public static let buttonMedallion = 40.0
    public static let smallButtonMedallion = 36.0
    /// A button medallion's ring width.
    public static let buttonRing = 3.0
    public static let mascotRest = 56.0
    /// The mascot in an empty state, beside its duotone icon.
    public static let mascotSlot = 96.0
    /// The mascot beside the live session's two-line note.
    public static let mascotNote = 64.0
    public static let historyBead = 18.0
    public static let historyBeadFinal = 24.0
    public static let historyBeadRing = 2.5
    /// An icon inside a button medallion or a row.
    public static let icon = 20.0
    /// A large icon in an empty state.
    public static let emptyStateIcon = 64.0
    /// Home's scene at its shortest, and the sheet that rounds up over it.
    public static let scene = 440.0
    /// A main or secondary button with a second line.
    public static let detailButton = 64.0
    /// The cat's canvas on the steps, and the taller, wider one its art fills
    /// so an umbrella fits.
    public static let sceneCat = 110.0
    public static let peekingCat = 116.0
    /// A reached step's medallion.
    public static let stepMedallion = 26.0
    /// Home's tiles.
    public static let climbTile = 152.0
    public static let nudgeTile = 112.0
    public static let weightTile = 148.0
    /// The whole-workout list: an island beside its lifts, the least a row is
    /// high, and the cat on the island you're at.
    public static let listIsle = 112.0
    public static let listRow = 104.0
    public static let listCat = 42.0
    /// The least width of a choice under a lift, such as "Change set 1".
    public static let listChoice = 100.0
    /// The dots of the trail between islands, middle to middle.
    public static let trailDot = 4.0
    public static let trailGap = 9.0
    /// The live session's own island, at its widest, and the cat on it.
    public static let stageIsle = 270.0
    public static let stageCat = 92.0
    /// The room the scene likes above the card, the least it keeps, and the sun
    /// at rest.
    public static let stage = 250.0
    public static let stageShortest = 104.0
    public static let sunResting = 42.0
    /// An icon in the tab bar.
    public static let tabIcon = 24.0
}
