import Foundation
import Testing
@testable import trufflo

// Nearby dogs of the foyer (2026-10-08), after the OCR review of 2026-10-10:
// the agreement belongs to one foyer and one account, and a stop never lands
// before the share already on its way.

private func freshDefaults() -> UserDefaults {
    UserDefaults(suiteName: "dev.memolabs.trufflo.tests.\(UUID().uuidString)")!
}

@Test func theAgreementBelongsToOneHouseholdAndOneAccount() {
    let consent = LivePositionConsent(defaults: freshDefaults())
    let household = UUID(), me = UUID()
    #expect(!consent.isGiven(householdID: household, userID: me))

    consent.give(householdID: household, userID: me)
    #expect(consent.isGiven(householdID: household, userID: me))
    #expect(!consent.isGiven(householdID: UUID(), userID: me), "another household is asked again")
    #expect(!consent.isGiven(householdID: household, userID: UUID()), "another account is asked again")

    consent.forget()
    #expect(!consent.isGiven(householdID: household, userID: me))
}

@Test func theFirstVersionsBareSwitchIsNeverReadAsAgreement() {
    let defaults = freshDefaults()
    defaults.set(true, forKey: LivePositionConsent.legacyKey)
    let consent = LivePositionConsent(defaults: defaults)
    #expect(!consent.isGiven(householdID: UUID(), userID: UUID()))
    consent.forget()
    #expect(defaults.object(forKey: LivePositionConsent.legacyKey) == nil)
}

@MainActor
private final class WriteLog {
    var writes: [String] = []
}

@MainActor
@Test func aStopAskedDuringAShareDeletesAfterIt() async {
    let sequencer = LivePositionSequencer()
    let log = WriteLog()
    let (started, didStart) = AsyncStream<Void>.makeStream()
    let (network, answer) = AsyncStream<Void>.makeStream()

    let share = Task { @MainActor in
        await sequencer.run {
            didStart.yield()
            for await _ in network { break }
            log.writes.append("share")
        }
    }
    for await _ in started { break }
    // The view that asked for the share goes away: the share still lands.
    share.cancel()

    let stop = Task { @MainActor in
        await sequencer.run { log.writes.append("stop") }
    }
    for _ in 0..<20 { await Task.yield() }
    #expect(log.writes.isEmpty, "the stop waits for the share on the network")

    answer.yield()
    answer.finish()
    await share.value
    await stop.value
    #expect(log.writes == ["share", "stop"])
}

@Test func aShortenedSearchNoLongerNamesTheChosenPlace() {
    #expect(PlanWalkSheet.fieldStillNames("Parc Monceau", query: "Parc Monceau"))
    #expect(PlanWalkSheet.fieldStillNames("Parc Monceau", query: " Parc Monceau "))
    #expect(!PlanWalkSheet.fieldStillNames("Parc Monceau", query: ""), "cleared")
    #expect(!PlanWalkSheet.fieldStillNames("Parc Monceau", query: "Pa"), "too short to search")
    #expect(!PlanWalkSheet.fieldStillNames("Parc Monceau", query: "Parc des Buttes"))
    #expect(!PlanWalkSheet.fieldStillNames(nil, query: "Parc Monceau"))
}
