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
    /// How far a finger comes in from the left edge before the page goes back.
    public static let backSwipe = 60.0
    public static let mainButton = 60.0
    public static let secondaryButton = 52.0
    public static let smallButton = 44.0
    /// Line width of every ring: medallions and the rest timer.
    public static let ring = 4.0
    public static let ruler = 48.0
    /// Points per step on the ruler, whatever the step.
    public static let rulerStep = 12.0
    /// A ruler tick that carries a label, a tick between labels, and their width.
    public static let rulerTickMajor = 24.0
    public static let rulerTickMinor = 12.0
    public static let rulerTickWidth = 2.0
    /// The ruler's fixed marker is 3 wide and as tall as a labelled tick.
    public static let rulerMarkerWidth = 3.0
    /// A two-way switch, such as the gym switch, and the inset of its sliding pill.
    public static let switchHeight = 44.0
    public static let switchInset = 4.0
    /// The width of Train's switch, beside the tab's name.
    public static let trainSwitch = 220.0
    /// The width of a switch between two short units, lb and kg.
    public static let unitSwitch = 112.0
    /// A workout's letter beside its name, on the Train tab.
    public static let letterMedallion = 32.0
    public static let buttonMedallion = 40.0
    public static let smallButtonMedallion = 36.0
    /// A button medallion's ring width.
    public static let buttonRing = 3.0
    /// The mascot in an empty state, beside its duotone icon.
    public static let mascotSlot = 96.0
    /// The mascot beside the live session's two-line note.
    public static let mascotNote = 64.0
    public static let historyBead = 18.0
    public static let historyBeadFinal = 24.0
    public static let historyBeadRing = 2.5
    /// An icon inside a button medallion or a row.
    public static let icon = 20.0
    /// A day in the row you pick one from, and the dot under a day that has something.
    public static let dayChip = 50.0
    public static let dayDot = 5.0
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
    /// Today's scene at its shortest, and its island at its widest.
    public static let todayScene = 404.0
    public static let todayIsle = 298.0
    /// A lift on Today's list: the least its row is high, the drawing of what you
    /// load, and the plant that takes its place.
    public static let todayRow = 50.0
    public static let todayLoad = 36.0
    public static let todayPlant = 44.0
    /// The whole-workout list: an island beside its lifts, the least a row is
    /// high, and the cat on the island you're at.
    public static let listIsle = 112.0
    public static let listRow = 104.0
    public static let listCat = 42.0
    /// The least width of a choice under a lift, such as "Change set 1".
    public static let listChoice = 100.0
    /// The Train tab's lift tiles: the least a tile is high, and the weight standing
    /// on its stairs.
    public static let liftTile = 136.0
    public static let liftTileLoad = 60.0
    /// The Train tab's trail: a past session's island, the least its row takes, and
    /// the cat on the newest one.
    public static let trailIsle = 124.0
    public static let trailRow = 112.0
    public static let trailCat = 44.0
    /// The dots of the trail between islands, middle to middle.
    public static let trailDot = 4.0
    public static let trailGap = 9.0
    /// The live session's own island, at its widest, and the cat on it.
    public static let stageIsle = 270.0
    public static let stageCat = 92.0
    /// The room the scene likes above the card, and the least it keeps.
    public static let stage = 250.0
    public static let stageShortest = 104.0
    /// The sun as the rest timer, where room is short, and while no rest runs.
    public static let sun = 84.0
    public static let sunSmall = 72.0
    public static let sunResting = 42.0
    /// The Lock Screen's card: the sun, and the cat on its button. iOS cuts the card
    /// off at 160 points high.
    public static let lockSun = 64.0
    public static let lockCat = 58.0
    /// Beside the camera: the sun and the cat in the Dynamic Island held open, and
    /// the countdown's room while it's closed.
    public static let islandSun = 52.0
    public static let islandCat = 44.0
    public static let islandTimer = 42.0
    /// A small island in the sky, and its button with the name under it.
    public static let skyIsle = 104.0
    public static let skyButton = 124.0
    /// The dots along the top: a lift's, and the ring around the one you're on.
    public static let dot = 9.0
    public static let dotRing = 23.0
    /// The plate, dumbbell or pin stack you swipe, and one weight on its wheel.
    public static let wheel = 136.0
    public static let wheelRow = 44.0
    /// A weight in the pin stack, the one the pin is in, and the pin.
    public static let stackPlate = 106.0
    public static let stackPinned = 118.0
    public static let pinWidth = 30.0
    /// What you'd load, drawn beside a lift you could swap to.
    public static let loadDrawing = 48.0
    /// The reps' paw prints: the room for a row of five, and a row's height,
    /// which shrinks from four rows on. Larger when there's no weight beside them.
    public static let paws = 142.0
    public static let pawRow = 29.0
    public static let pawRowOfFour = 23.0
    public static let pawsAlone = 200.0
    public static let pawRowAlone = 36.0
    /// The weight and the reps, each with its caption.
    public static let numbers = 166.0
    /// A key on the number pad.
    public static let padKey = 48.0
    /// An icon in the tab bar.
    public static let tabIcon = 24.0
}
