/// The moments that get a haptic. A haptic marks something that happened to
/// your training, never a plain tap; a failed set gets the same tap as any
/// other.
public enum HapticMoment: String, Sendable, CaseIterable {
    /// One light, crisp tap.
    case setLogged
    /// A faint tick per step of a weight, or per paw print.
    case rulerStep
    /// One deep thud as a plate's weight settles.
    case plateLanded
    /// Two quick knocks as a dumbbell's does.
    case dumbbellLanded
    /// One sharp click as the pin goes in.
    case pinLanded
    /// Two light taps, in place of the set-logged tap.
    case supersetDone
    /// A firm double tap as the sun turns Go.
    case restOver
    /// Three taps, each firmer than the last, as a jog starts.
    case jogStarts
    /// Three taps, each softer than the last, as a walk starts.
    case walkStarts
    /// Success, as the hold to finish completes or a run ends.
    case workoutSaved
    /// Success, as the cat lands on a step that made the week, or the first
    /// one after a break.
    case milestone
}
