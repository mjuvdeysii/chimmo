import Foundation

/// One active instrument panel. Choosing an open panel brings back the
/// landscape. The sound presets belong to the sound mixer.
enum FieldPanel: Equatable, CaseIterable {
    case music, sound, time, wind, choir

    func toggled(from active: Self?) -> Self? {
        active == self ? nil : self
    }

    var parent: Self? { self == .wind ? .sound : nil }
}

/// Logical widths are measured inside the safe area. Reserve the same
/// trailing three positions even when a countdown replaces the clock.
struct FieldToolbarLayout: Equatable {
    let inset: CGFloat
    let slot: CGFloat
    let detachedUndo: Bool
    let roomForWordmark: Bool

    init(width: CGFloat) {
        let safe = width.isFinite ? max(0, width) : 0
        detachedUndo = safe < 368
        let columns: CGFloat = detachedUndo ? 7 : 8
        inset = min(20, max(0, (safe - columns * 44) / 2))
        slot = min(54, max(44, (safe - 2 * inset) / columns))
        roomForWordmark = safe - 2 * inset >= 5 * slot + 99
    }
}

/// A single local flag per lesson, with no history, time stamp or identifier.
enum FieldLesson: String, CaseIterable {
    case water, phrase, sketch, atlas, rail, reef, house, lake

    private var key: String { "app.chimmo.field.lesson." + rawValue }
    func isPending(in store: UserDefaults) -> Bool { !store.bool(forKey: key) }
    func complete(in store: UserDefaults) { store.set(true, forKey: key) }
}
