//
//  School.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//


import Foundation
import SwiftUI

struct School: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let logoSystemName: String
    let studentCount: Int
}

enum Gender: String, CaseIterable, Identifiable {
    case male = "Male", female = "Female", nonBinary = "Non-binary"
    var id: String { rawValue }
}

// MARK: - Global chat session tracking
// Tracks which clone conversation (by clone owner uid) is currently visible.
// Used to suppress foreground notifications when the matching chat is open.
final class ChatSessionTracker {
    static let shared = ChatSessionTracker()
    private init() {}

    // The uid of the clone owner for the chat currently presented, if any.
    // Access from main queue only.
    private(set) var openCloneOwnerId: String? = nil
    // The conversation id for the currently presented chat, if known/expected.
    private(set) var openConversationId: String? = nil

    func setOpenChat(cloneOwnerId: String?, conversationId: String? = nil) {
        openCloneOwnerId = cloneOwnerId
        openConversationId = conversationId
    }

    func isOpenChat(cloneOwnerId: String?) -> Bool {
        guard let open = openCloneOwnerId, let id = cloneOwnerId else { return false }
        return open == id
    }

    func isOpenChat(conversationId: String?) -> Bool {
        guard let open = openConversationId, let cid = conversationId else { return false }
        return open == cid
    }
}
