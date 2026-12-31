import AudioToolbox
import Foundation

/// The run's notes, played right away for a hold's timer. The silent switch mutes them
/// and music plays on.
enum ChangeSound: String {
    case starts = "run-jog"
    case ends = "run-walk"
    case allOver = "run-done"

    private static var loaded: [ChangeSound: SystemSoundID] = [:]

    func play() {
        if Self.loaded[self] == nil, let url = Bundle.main.url(forResource: rawValue, withExtension: "wav") {
            var id = SystemSoundID()
            guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return }
            Self.loaded[self] = id
        }
        if let id = Self.loaded[self] { AudioServicesPlaySystemSound(id) }
    }
}
