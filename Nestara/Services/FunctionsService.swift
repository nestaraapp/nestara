import Foundation
import FirebaseFunctions

@Observable
@MainActor
final class FunctionsService {
    static let shared = FunctionsService()

    private let functions = Functions.functions(region: "us-central1")

    private init() {}

    struct AwardPointsResponse: Decodable {
        let pointsAwarded: Int
        let onTime: Bool
        let completionId: String
    }

    func awardPointsForCompletion(familyId: String,
                                  choreId: String,
                                  photoUrl: String?,
                                  delegated: Bool = false) async throws -> AwardPointsResponse {
        let callable = functions.httpsCallable("awardPointsForCompletion")
        let data: [String: Any] = [
            "familyId": familyId,
            "choreId": choreId,
            "photoUrl": photoUrl ?? NSNull(),
            "delegated": delegated
        ]
        let result = try await callable.call(data)
        guard let dict = result.data as? [String: Any] else {
            throw FunctionsCallError.malformedResponse
        }
        let json = try JSONSerialization.data(withJSONObject: dict)
        return try JSONDecoder().decode(AwardPointsResponse.self, from: json)
    }

    func sendTestEmail(to recipient: String,
                       subject: String? = nil,
                       body: String? = nil) async throws {
        let callable = functions.httpsCallable("sendTestEmail")
        var payload: [String: Any] = ["to": recipient]
        if let subject { payload["subject"] = subject }
        if let body { payload["body"] = body }
        _ = try await callable.call(payload)
    }

    func generateAgendaPreview(memberId: String) async throws -> String {
        let callable = functions.httpsCallable("generateAgendaPreview")
        let result = try await callable.call(["memberId": memberId])
        guard let dict = result.data as? [String: Any],
              let html = dict["html"] as? String else {
            throw FunctionsCallError.malformedResponse
        }
        return html
    }

    func submitTodoItem(itemId: String,
                        familyId: String,
                        photoUrl: String?) async throws {
        let callable = functions.httpsCallable("submitTodoItem")
        let payload: [String: Any] = [
            "itemId": itemId,
            "familyId": familyId,
            "photoUrl": photoUrl ?? NSNull()
        ]
        _ = try await callable.call(payload)
    }

    func approveTodoItem(itemId: String, familyId: String) async throws {
        let callable = functions.httpsCallable("approveTodoItem")
        _ = try await callable.call(["itemId": itemId, "familyId": familyId])
    }

    func rejectTodoItem(itemId: String,
                        familyId: String,
                        reason: String?) async throws {
        let callable = functions.httpsCallable("rejectTodoItem")
        let payload: [String: Any] = [
            "itemId": itemId,
            "familyId": familyId,
            "reason": reason ?? NSNull()
        ]
        _ = try await callable.call(payload)
    }
}

enum FunctionsCallError: LocalizedError {
    case malformedResponse

    var errorDescription: String? {
        switch self {
        case .malformedResponse:
            return "We got an unexpected reply from Nestara."
        }
    }
}
