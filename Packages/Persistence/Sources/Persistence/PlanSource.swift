import Foundation
import GRDB

/// Where automatic plan updates read the plan, and what they last found.
public struct PlanSource: Sendable, Equatable {
    /// An `https` address on your private network.
    public let address: String
    /// When a file was last read from it.
    public let checkedAt: Date
    /// SHA-256, in hex, of the last published file put to use. Nil when the
    /// address hasn't brought one yet.
    public let digest: String?

    public init(address: String, checkedAt: Date, digest: String?) {
        self.address = address
        self.checkedAt = checkedAt
        self.digest = digest
    }
}

extension AppDatabase {
    /// Turns automatic updates on, or notes what a check found. A nil digest
    /// keeps the one saved before. Nil turns updates off: the address goes,
    /// and the plan stays.
    public func setPlanSource(_ source: PlanSource?) async throws {
        try await writer.write { db in try Self.setPlanSource(db, source) }
    }

    static func setPlanSource(_ db: Database, _ source: PlanSource?) throws {
        guard let source else {
            try db.execute(sql: """
                UPDATE settings SET plan_url = NULL, plan_checked_at = NULL, plan_digest = NULL WHERE id = 1
                """)
            return
        }
        try db.execute(
            sql: """
                UPDATE settings SET plan_url = ?, plan_checked_at = ?, plan_digest = COALESCE(?, plan_digest)
                WHERE id = 1
                """,
            arguments: [source.address, source.checkedAt, source.digest]
        )
    }
}
