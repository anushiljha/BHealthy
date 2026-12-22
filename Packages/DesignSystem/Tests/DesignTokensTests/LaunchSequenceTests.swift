import Testing
@testable import DesignTokens

struct LaunchSequenceTests {
    /// The cat on each step of a three-lift week, awake and asleep.
    static let sequences: [LaunchSequence] = (0...3).flatMap { step in
        [LaunchSequence.Point(x: 49, y: 103), .init(x: 37, y: 137)].map { eye in
            let feet = StepLayout(steps: 3, width: 402).feet(on: step)
            let scale = Sizes.sceneCat / 140
            return LaunchSequence(
                width: 402, height: 874,
                cat: .init(origin: .init(x: feet.x - 70 * scale, y: 165 + feet.y - 184 * scale), scale: scale, height: 184, eye: eye)
            )
        }
    }

    @Test func itIsOverInASecondAndAHalf() {
        #expect(LaunchSequence.duration < 1.5)
    }

    @Test("It opens on the launch screen's mark", arguments: sequences)
    func opensOnTheMark(sequence: LaunchSequence) {
        let frame = sequence.frame(at: 0)
        #expect(!frame.isCatShown)
        #expect(frame.squeeze == 0 && frame.letterWidth == 1 && frame.letterOpacity == 1 && frame.light == 0)
        // The green's opening stays hidden behind the mark.
        #expect((frame.hole ?? .infinity) < LaunchSequence.mark / 2)
    }

    @Test("The eye is exactly where the mark was, and as wide", arguments: sequences)
    func eyeTakesOverTheMark(sequence: LaunchSequence) {
        for time in [0, 0.3, 0.42] {
            let frame = sequence.frame(at: time)
            let eye = frame.place(sequence.cat.eye)
            #expect(abs(eye.x - 201) < 1e-9 && abs(eye.y - 437) < 1e-9)
            #expect(abs(frame.scale * LaunchSequence.eyeRadius * 2 - LaunchSequence.mark) < 1e-9)
        }
    }

    @Test("The whole face shows before the blink", arguments: sequences)
    func theFaceIsOnScreen(sequence: LaunchSequence) {
        let frame = sequence.frame(at: 0.8)
        #expect(frame.hole == nil)
        #expect(frame.pupil > 5 && frame.light == 1 && frame.lid == 1)
        // The head runs 31 units left of the eye and 85 to its right.
        let eye = sequence.cat.eye
        #expect(frame.place(.init(x: eye.x - 31, y: eye.y)).x > 0)
        #expect(frame.place(.init(x: eye.x + 73, y: eye.y)).x < 402)
    }

    @Test("It ends as Home's own cat", arguments: sequences)
    func endsAsHomesCat(sequence: LaunchSequence) {
        for time in [LaunchSequence.duration, 5] {
            let frame = sequence.frame(at: time)
            #expect(abs(frame.scale - sequence.cat.scale) < 1e-9)
            #expect(abs(frame.origin.x - sequence.cat.origin.x) < 1e-9)
            #expect(abs(frame.origin.y - sequence.cat.origin.y) < 1e-9)
            #expect(abs(frame.wide - 1) < 1e-9 && abs(frame.tall - 1) < 1e-9 && abs(frame.lid - 1) < 1e-9)
            #expect(frame.hole == nil && !frame.isWideAwake)
        }
    }

    @Test("The launch's own eyes go while they're shut")
    func eyesChangeHandsInTheBlink() throws {
        let frames = stride(from: 0, through: LaunchSequence.duration, by: 0.001).map(Self.sequences[0].frame)
        let change = try #require(frames.firstIndex { !$0.isWideAwake })
        #expect(frames[change].lid < 0.09)
        // They sit still under the squash and stretch, which starts after.
        #expect(frames[..<change].allSatisfy { $0.wide == 1 && $0.tall == 1 })
    }

    @Test("Nothing jumps between two frames at 120 Hz", arguments: sequences)
    func movesSmoothly(sequence: LaunchSequence) {
        var last = sequence.frame(at: 0)
        for index in 1...180 {
            let next = sequence.frame(at: Double(index) / 120)
            // The nose, a point in the middle of the face.
            let nose = LaunchSequence.Point(x: sequence.cat.eye.x + 21, y: sequence.cat.eye.y + 10)
            let from = last.place(nose), to = next.place(nose)
            #expect(abs(to.x - from.x) < 16 && abs(to.y - from.y) < 24)
            #expect(abs(next.tall - last.tall) < 0.05 && abs(next.wide - last.wide) < 0.05)
            last = next
        }
    }

    @Test func mixingColorsMeetsBothEnds() {
        let mark = LaunchColors.disc, iris = LaunchColors.iris
        #expect(mark.mixed(with: iris, by: 0) == mark)
        #expect(abs(mark.mixed(with: iris, by: 1).green - iris.green) < 1e-12)
        #expect(abs(mark.mixed(with: iris, by: 0.5).red - (mark.red + iris.red) / 2) < 1e-12)
    }
}
