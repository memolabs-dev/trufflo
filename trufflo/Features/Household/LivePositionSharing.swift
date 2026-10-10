import Foundation

/// The member's agreement to share their position with the foyer during their
/// balades (2026-10-08). It is given to one foyer, by one account: another
/// foyer or another account reads it as off, and leaving, signing out or the
/// global erasure forget it, so a new foyer is never shown a position without
/// being agreed to again.
struct LivePositionConsent {
    static let key = "foyer.livePositionConsent"
    /// The first version kept a bare Bool for every foyer. It is never read as
    /// agreement any more, only removed.
    static let legacyKey = "foyer.sharesLivePosition"

    let defaults: UserDefaults

    func isGiven(householdID: UUID, userID: UUID) -> Bool {
        defaults.string(forKey: Self.key) == Self.value(householdID, userID)
    }

    func give(householdID: UUID, userID: UUID) {
        defaults.set(Self.value(householdID, userID), forKey: Self.key)
        defaults.removeObject(forKey: Self.legacyKey)
    }

    func forget() {
        defaults.removeObject(forKey: Self.key)
        defaults.removeObject(forKey: Self.legacyKey)
    }

    private static func value(_ householdID: UUID, _ userID: UUID) -> String {
        "\(householdID.uuidString):\(userID.uuidString)"
    }
}

/// Runs the live position writes one after the other, in the order they were
/// asked. A stop asked while a share is on the network deletes after that
/// share lands, never before it, so a balade that ended or a setting turned
/// off cannot leave a position behind for its two minutes. A queued write is
/// not cancelled with the view that asked for it.
@MainActor
final class LivePositionSequencer {
    private var last: Task<Void, Never>?

    func run(_ work: @escaping @MainActor () async -> Void) async {
        let previous = last
        let task = Task { @MainActor in
            await previous?.value
            await work()
        }
        last = task
        await task.value
    }
}

extension LivePositionConsent {
    /// What leaves the iPhone, said wherever the setting can be turned on.
    static let disclosure = String(localized: "Pendant vos balades seulement, votre position, arrondie à une dizaine de mètres, est visible des membres de ce foyer et de personne d'autre. Vous êtes prévenu quand l'un d'eux, qui l'a activé aussi, passe à moins de 50 m. Elle est effacée à la fin de la balade, et le serveur l'oublie deux minutes après le dernier envoi.")
}
