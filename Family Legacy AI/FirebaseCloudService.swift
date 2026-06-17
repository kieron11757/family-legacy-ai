import Foundation

struct CloudSnapshot: Codable {
    let updatedAt: Date
    let people: [Person]
    let memories: [LegacyMemory]
    let relationships: [RelationshipLink]
}

enum FamilyRole: String, Codable, CaseIterable {
    case owner
    case editor
    case viewer
}

struct FamilyGroup: Identifiable, Codable {
    let id: String
    let name: String
    let role: FamilyRole
}

struct FamilyInvite: Identifiable, Codable {
    let id: String
    let familyID: String
    let familyName: String
    let email: String
    let role: FamilyRole
    let status: String
    let expiresAt: Date?
    let createdByUid: String?
}

private struct FirebaseSettings {
    let apiKey: String
    let projectID: String
    let acceptInviteFunctionURL: String

    static func fromBundle() -> FirebaseSettings {
        let info = Bundle.main.infoDictionary
        let apiKey = (info?["FIREBASE_API_KEY"] as? String) ?? "YOUR_FIREBASE_API_KEY"
        let projectID = (info?["FIREBASE_PROJECT_ID"] as? String) ?? "YOUR_FIREBASE_PROJECT_ID"
        let functionURL = (info?["FIREBASE_ACCEPT_INVITE_FUNCTION_URL"] as? String) ?? ""
        return FirebaseSettings(apiKey: apiKey, projectID: projectID, acceptInviteFunctionURL: functionURL)
    }

    var isConfigured: Bool {
        !apiKey.isEmpty && !projectID.isEmpty && !apiKey.contains("YOUR_") && !projectID.contains("YOUR_")
    }

    var hasInviteFunctionConfigured: Bool {
        !acceptInviteFunctionURL.isEmpty && !acceptInviteFunctionURL.contains("YOUR_")
    }
}

private struct FirebaseSession {
    let idToken: String
    let localID: String
    let email: String
}

enum CloudSyncError: LocalizedError {
    case firebaseNotConfigured
    case unauthenticated
    case malformedPayload
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .firebaseNotConfigured:
            return "Firebase is not configured. Set FIREBASE_API_KEY and FIREBASE_PROJECT_ID in build settings."
        case .unauthenticated:
            return "You must sign in before syncing."
        case .malformedPayload:
            return "The cloud payload could not be decoded."
        case .serverError(let message):
            return message
        }
    }
}

protocol CloudSyncService {
    var activeFamilyID: String? { get }
    var signedInEmail: String? { get }
    var signedInUserID: String? { get }

    func signInOrCreate(email: String, password: String) async throws
    func createFamily(name: String) async throws -> FamilyGroup
    func listFamilies() async throws -> [FamilyGroup]
    func switchFamily(familyID: String) async throws
    func createInvite(email: String, role: FamilyRole) async throws -> FamilyInvite
    func listInvites() async throws -> [FamilyInvite]
    func acceptInvite(code: String) async throws
    func revokeInvite(code: String) async throws
    func upload(snapshot: CloudSnapshot) async throws
    func download() async throws -> CloudSnapshot?
}

final class FirebaseCloudService: CloudSyncService {
    private let settings = FirebaseSettings.fromBundle()
    private var session: FirebaseSession?
    private(set) var activeFamilyID: String?

    var signedInEmail: String? {
        session?.email
    }

    var signedInUserID: String? {
        session?.localID
    }

    private struct MembershipRecord {
        var activeFamilyID: String?
        var familyIDs: [String]
    }

    func signInOrCreate(email: String, password: String) async throws {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }

        do {
            session = try await signIn(email: email, password: password)
        } catch {
            session = try await signUp(email: email, password: password)
        }

        let membership = try await getMembership()
        activeFamilyID = membership.activeFamilyID ?? membership.familyIDs.first
    }

    func createFamily(name: String) async throws -> FamilyGroup {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw CloudSyncError.serverError("Family name cannot be empty.")
        }

        let familyID = UUID().uuidString
        try await patchDocument(path: "familyGroups/\(familyID)", fields: [
            "name": ["stringValue": trimmedName],
            "ownerUid": ["stringValue": session.localID],
            "createdAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())]
        ])

        try await patchDocument(path: "familyGroups/\(familyID)/members/\(session.localID)", fields: [
            "email": ["stringValue": session.email],
            "role": ["stringValue": FamilyRole.owner.rawValue],
            "joinedAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())]
        ])

        var membership = try await getMembership()
        if !membership.familyIDs.contains(familyID) {
            membership.familyIDs.append(familyID)
        }
        membership.activeFamilyID = familyID
        try await saveMembership(membership)
        activeFamilyID = familyID

        return FamilyGroup(id: familyID, name: trimmedName, role: .owner)
    }

    func listFamilies() async throws -> [FamilyGroup] {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        let membership = try await getMembership()
        var groups: [FamilyGroup] = []

        for familyID in membership.familyIDs {
            guard
                let familyDoc = try await getDocument(path: "familyGroups/\(familyID)"),
                let familyFields = familyDoc["fields"] as? [String: Any],
                let name = stringField("name", from: familyFields)
            else {
                continue
            }

            var role: FamilyRole = .viewer
            if let memberDoc = try await getDocument(path: "familyGroups/\(familyID)/members/\(session.localID)"),
               let memberFields = memberDoc["fields"] as? [String: Any],
               let roleValue = stringField("role", from: memberFields),
               let parsedRole = FamilyRole(rawValue: roleValue) {
                role = parsedRole
            }

            groups.append(FamilyGroup(id: familyID, name: name, role: role))
        }

        if activeFamilyID == nil {
            activeFamilyID = membership.activeFamilyID ?? groups.first?.id
        }
        return groups.sorted(by: { $0.name < $1.name })
    }

    func switchFamily(familyID: String) async throws {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard session != nil else {
            throw CloudSyncError.unauthenticated
        }

        var membership = try await getMembership()
        guard membership.familyIDs.contains(familyID) else {
            throw CloudSyncError.serverError("You are not a member of that family.")
        }
        membership.activeFamilyID = familyID
        try await saveMembership(membership)
        activeFamilyID = familyID
    }

    func createInvite(email: String, role: FamilyRole) async throws -> FamilyInvite {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }
        guard let familyID = activeFamilyID else {
            throw CloudSyncError.serverError("Select an active family first.")
        }

        let familyName = try await familyNameForID(familyID) ?? "Family Vault"
        let inviteCode = String(UUID().uuidString.prefix(8)).uppercased()
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let expirationDate = Date().addingTimeInterval(60 * 60 * 24 * 7)

        try await patchDocument(path: "familyInvites/\(inviteCode)", fields: [
            "familyID": ["stringValue": familyID],
            "familyName": ["stringValue": familyName],
            "email": ["stringValue": normalizedEmail],
            "role": ["stringValue": role.rawValue],
            "status": ["stringValue": "pending"],
            "createdByUid": ["stringValue": session.localID],
            "createdAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())],
            "expiresAt": ["timestampValue": ISO8601DateFormatter().string(from: expirationDate)]
        ])

        return FamilyInvite(
            id: inviteCode,
            familyID: familyID,
            familyName: familyName,
            email: normalizedEmail,
            role: role,
            status: "pending",
            expiresAt: expirationDate,
            createdByUid: session.localID
        )
    }

    func listInvites() async throws -> [FamilyInvite] {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        let docs = try await listDocuments(collectionPath: "familyInvites")
        let currentFamily = activeFamilyID
        var invites: [FamilyInvite] = []

        for doc in docs {
            guard
                let name = doc["name"] as? String,
                let code = name.split(separator: "/").last.map(String.init),
                let fields = doc["fields"] as? [String: Any],
                let familyID = stringField("familyID", from: fields),
                let familyName = stringField("familyName", from: fields),
                let email = stringField("email", from: fields),
                let roleValue = stringField("role", from: fields),
                let role = FamilyRole(rawValue: roleValue),
                let status = stringField("status", from: fields)
            else {
                continue
            }

            if let currentFamily, familyID != currentFamily {
                continue
            }

            let createdByUid = stringField("createdByUid", from: fields)
            let expiresAt = timestampField("expiresAt", from: fields)

            let isRecipient = email.lowercased() == session.email.lowercased()
            let isCreator = createdByUid == session.localID
            if !isRecipient && !isCreator {
                continue
            }

            var resolvedStatus = status
            if status == "pending", let expiresAt, expiresAt < Date() {
                resolvedStatus = "expired"
                try? await patchDocument(path: "familyInvites/\(code)", fields: [
                    "status": ["stringValue": "expired"],
                    "expiredAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())]
                ])
            }

            invites.append(
                FamilyInvite(
                    id: code,
                    familyID: familyID,
                    familyName: familyName,
                    email: email,
                    role: role,
                    status: resolvedStatus,
                    expiresAt: expiresAt,
                    createdByUid: createdByUid
                )
            )
        }

        return invites.sorted(by: { $0.id > $1.id })
    }

    func acceptInvite(code: String) async throws {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        guard settings.hasInviteFunctionConfigured else {
            throw CloudSyncError.serverError("Invite acceptance requires trusted backend configuration. Set FIREBASE_ACCEPT_INVITE_FUNCTION_URL in build settings.")
        }

        guard
            let inviteDoc = try await getDocument(path: "familyInvites/\(code.uppercased())"),
            let fields = inviteDoc["fields"] as? [String: Any],
            let inviteFamilyID = stringField("familyID", from: fields),
            let inviteEmail = stringField("email", from: fields),
            let roleValue = stringField("role", from: fields),
            let inviteRole = FamilyRole(rawValue: roleValue),
            let status = stringField("status", from: fields)
        else {
            throw CloudSyncError.serverError("Invite code was not found.")
        }

        if let expiresAt = timestampField("expiresAt", from: fields), expiresAt < Date() {
            try? await patchDocument(path: "familyInvites/\(code.uppercased())", fields: [
                "status": ["stringValue": "expired"],
                "expiredAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())]
            ])
            throw CloudSyncError.serverError("This invite has expired.")
        }

        guard inviteEmail.lowercased() == session.email.lowercased() else {
            throw CloudSyncError.serverError("This invite belongs to a different email.")
        }
        guard status == "pending" else {
            throw CloudSyncError.serverError("This invite is no longer pending.")
        }

        try await acceptInviteThroughTrustedBackend(code: code.uppercased(), expectedFamilyID: inviteFamilyID, expectedRole: inviteRole)

        var membership = try await getMembership()
        if !membership.familyIDs.contains(inviteFamilyID) {
            membership.familyIDs.append(inviteFamilyID)
        }
        membership.activeFamilyID = inviteFamilyID
        try await saveMembership(membership)
        activeFamilyID = inviteFamilyID
    }

    private func acceptInviteThroughTrustedBackend(code: String, expectedFamilyID: String, expectedRole: FamilyRole) async throws {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        guard let endpoint = URL(string: settings.acceptInviteFunctionURL) else {
            throw CloudSyncError.serverError("Invalid FIREBASE_ACCEPT_INVITE_FUNCTION_URL.")
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "inviteCode": code,
            "familyID": expectedFamilyID,
            "role": expectedRole.rawValue
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CloudSyncError.serverError("Invalid backend response for invite acceptance.")
        }

        guard 200..<300 ~= http.statusCode else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw CloudSyncError.serverError("Trusted invite acceptance failed: \(text.isEmpty ? "HTTP \(http.statusCode)" : text)")
        }
    }

    func revokeInvite(code: String) async throws {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        guard
            let inviteDoc = try await getDocument(path: "familyInvites/\(code.uppercased())"),
            let fields = inviteDoc["fields"] as? [String: Any],
            let createdByUid = stringField("createdByUid", from: fields),
            let status = stringField("status", from: fields)
        else {
            throw CloudSyncError.serverError("Invite code was not found.")
        }

        guard createdByUid == session.localID else {
            throw CloudSyncError.serverError("Only the invite creator can revoke this invite.")
        }
        guard status == "pending" else {
            throw CloudSyncError.serverError("Only pending invites can be revoked.")
        }

        try await patchDocument(path: "familyInvites/\(code.uppercased())", fields: [
            "status": ["stringValue": "revoked"],
            "revokedAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())],
            "revokedByUid": ["stringValue": session.localID]
        ])
    }

    func upload(snapshot: CloudSnapshot) async throws {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }

        guard let session else {
            throw CloudSyncError.unauthenticated
        }
        guard let familyID = activeFamilyID else {
            throw CloudSyncError.serverError("No active family selected.")
        }

        let endpoint = firestoreDocumentURL(path: "familyVaults/\(familyID)")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        let encoded = try JSONEncoder().encode(snapshot)
        let jsonString = String(data: encoded, encoding: .utf8) ?? "{}"
        let body: [String: Any] = [
            "fields": [
                "payload": ["stringValue": jsonString],
                "ownerEmail": ["stringValue": session.email],
                "familyID": ["stringValue": familyID],
                "updatedAt": ["timestampValue": ISO8601DateFormatter().string(from: Date())]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw CloudSyncError.serverError("Failed to upload vault to Firestore.")
        }
    }

    func download() async throws -> CloudSnapshot? {
        guard settings.isConfigured else {
            throw CloudSyncError.firebaseNotConfigured
        }

        guard let session else {
            throw CloudSyncError.unauthenticated
        }
        guard let familyID = activeFamilyID else {
            throw CloudSyncError.serverError("No active family selected.")
        }

        var request = URLRequest(url: firestoreDocumentURL(path: "familyVaults/\(familyID)"))
        request.httpMethod = "GET"
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CloudSyncError.serverError("Invalid Firestore response.")
        }

        if http.statusCode == 404 {
            return nil
        }

        guard 200..<300 ~= http.statusCode else {
            throw CloudSyncError.serverError("Failed to download vault from Firestore.")
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let fields = json?["fields"] as? [String: Any]
        let payloadField = fields?["payload"] as? [String: Any]
        let payload = payloadField?["stringValue"] as? String
        guard let payload, let payloadData = payload.data(using: .utf8) else {
            return nil
        }

        guard let decoded = try? JSONDecoder().decode(CloudSnapshot.self, from: payloadData) else {
            throw CloudSyncError.malformedPayload
        }

        return decoded
    }

    private func signIn(email: String, password: String) async throws -> FirebaseSession {
        let endpoint = "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=\(settings.apiKey)"
        let json = try await authCall(urlString: endpoint, email: email, password: password)
        return try parseSession(json: json)
    }

    private func signUp(email: String, password: String) async throws -> FirebaseSession {
        let endpoint = "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(settings.apiKey)"
        let json = try await authCall(urlString: endpoint, email: email, password: password)
        return try parseSession(json: json)
    }

    private func authCall(urlString: String, email: String, password: String) async throws -> [String: Any] {
        guard let url = URL(string: urlString) else {
            throw CloudSyncError.serverError("Invalid Firebase URL.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "email": email,
            "password": password,
            "returnSecureToken": true
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CloudSyncError.serverError("Invalid Firebase Auth response.")
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]

        if !(200..<300).contains(http.statusCode),
           let err = json["error"] as? [String: Any],
           let message = err["message"] as? String {
            throw CloudSyncError.serverError("Firebase Auth error: \(message)")
        }

        return json
    }

    private func parseSession(json: [String: Any]) throws -> FirebaseSession {
        guard
            let idToken = json["idToken"] as? String,
            let localID = json["localId"] as? String,
            let email = json["email"] as? String
        else {
            throw CloudSyncError.serverError("Firebase Auth payload was incomplete.")
        }

        return FirebaseSession(idToken: idToken, localID: localID, email: email)
    }

    private func firestoreDocumentURL(path: String) -> URL {
        URL(string: "https://firestore.googleapis.com/v1/projects/\(settings.projectID)/databases/(default)/documents/\(path)")!
    }

    private func patchDocument(path: String, fields: [String: Any]) async throws {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        var request = URLRequest(url: firestoreDocumentURL(path: path))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        request.httpBody = try JSONSerialization.data(withJSONObject: ["fields": fields])

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw CloudSyncError.serverError("Failed to write Firestore document: \(path)")
        }
    }

    private func getDocument(path: String) async throws -> [String: Any]? {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        var request = URLRequest(url: firestoreDocumentURL(path: path))
        request.httpMethod = "GET"
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CloudSyncError.serverError("Invalid Firestore response.")
        }
        if http.statusCode == 404 {
            return nil
        }
        guard 200..<300 ~= http.statusCode else {
            throw CloudSyncError.serverError("Failed to fetch Firestore document: \(path)")
        }
        return try JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private func listDocuments(collectionPath: String) async throws -> [[String: Any]] {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        var request = URLRequest(url: firestoreDocumentURL(path: collectionPath))
        request.httpMethod = "GET"
        request.setValue("Bearer \(session.idToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw CloudSyncError.serverError("Failed to list Firestore collection: \(collectionPath)")
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return json?["documents"] as? [[String: Any]] ?? []
    }

    private func familyNameForID(_ familyID: String) async throws -> String? {
        guard let doc = try await getDocument(path: "familyGroups/\(familyID)"),
              let fields = doc["fields"] as? [String: Any] else {
            return nil
        }
        return stringField("name", from: fields)
    }

    private func getMembership() async throws -> MembershipRecord {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        guard let doc = try await getDocument(path: "userMemberships/\(session.localID)"),
              let fields = doc["fields"] as? [String: Any] else {
            return MembershipRecord(activeFamilyID: nil, familyIDs: [])
        }

        let active = stringField("activeFamilyID", from: fields)
        let families = stringArrayField("familyIDs", from: fields)
        return MembershipRecord(activeFamilyID: active, familyIDs: families)
    }

    private func saveMembership(_ membership: MembershipRecord) async throws {
        guard let session else {
            throw CloudSyncError.unauthenticated
        }

        var fields: [String: Any] = [
            "familyIDs": [
                "arrayValue": [
                    "values": membership.familyIDs.map { ["stringValue": $0] }
                ]
            ]
        ]
        if let active = membership.activeFamilyID {
            fields["activeFamilyID"] = ["stringValue": active]
        }
        try await patchDocument(path: "userMemberships/\(session.localID)", fields: fields)
    }

    private func stringField(_ key: String, from fields: [String: Any]) -> String? {
        let value = fields[key] as? [String: Any]
        return value?["stringValue"] as? String
    }

    private func timestampField(_ key: String, from fields: [String: Any]) -> Date? {
        let value = fields[key] as? [String: Any]
        guard let raw = value?["timestampValue"] as? String else { return nil }
        return ISO8601DateFormatter().date(from: raw)
    }

    private func stringArrayField(_ key: String, from fields: [String: Any]) -> [String] {
        guard let arr = fields[key] as? [String: Any],
              let arrayValue = arr["arrayValue"] as? [String: Any],
              let values = arrayValue["values"] as? [[String: Any]] else {
            return []
        }
        return values.compactMap { $0["stringValue"] as? String }
    }
}
