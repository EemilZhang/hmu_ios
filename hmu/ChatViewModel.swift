import Foundation
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import FirebaseStorage
import AVFoundation
import CoreGraphics

struct ChatMessage: Identifiable, Hashable, Codable {
    let id: String
    let role: String
    let content: String
    let senderId: String
    let type: String
    let createdAt: Date?
    let audioStatus: String?
    let audioStoragePath: String?
    let audioContentType: String?
}

struct DirectoryUser: Identifiable, Hashable {
    let id: String            // Firestore uid
    let displayName: String
    let avatarURL: URL?
    let isOnline: Bool
    let friendsCount: Int
}

@MainActor
final class ChatViewModel: NSObject, ObservableObject {
    // Inputs
    let targetUser: DirectoryUser

    // Outputs
    @Published var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published var sending = false
    @Published var currentlyPlayingMessageId: String? = nil

    private let functions = Functions.functions()
    private var listener: ListenerRegistration?
    private var conversationId: String?
    private var audioPlayer: AVAudioPlayer?
    private var playerMessageId: String?
    @Published private(set) var audioLocalURLs: [String: URL] = [:]
    @Published private(set) var audioIsFetching: [String: Bool] = [:]
    @Published private(set) var playbackProgressByMessageId: [String: Double] = [:]
    @Published private(set) var playbackLevelByMessageId: [String: CGFloat] = [:]
    @Published private(set) var audioDurationByMessageId: [String: TimeInterval] = [:]
    private var playbackUpdateTimer: Timer?
    private var hasLoadedCacheOnce = false

    init(targetUser: DirectoryUser) {
         self.targetUser = targetUser
    }

    deinit { listener?.remove() }

    func startListening() {
        guard let currentUid = Auth.auth().currentUser?.uid else { return }
        // Prefer previously known conversation id
        if let cid = conversationId {
            // Load cached messages for known conversation id before attaching
            loadCachedMessagesIfNeeded(cacheKey: cid)
            attach(to: cid)
            return
        }

        // Prefer deterministic conversation id: "<human>:ai:<cloneOwner>"
        let db = Firestore.firestore()
        let deterministicId = "\(currentUid):ai:\(targetUser.id)"
        print("[ChatVM] Trying deterministic conversation id=\(deterministicId)")

        // Load cached messages quickly using a stable key while we resolve the conversation id
        let participants = [currentUid, targetUser.id].sorted()
        let participantsKey = ChatViewModel.makeConversationId(participants[0], participants[1])
        loadCachedMessagesIfNeeded(cacheKey: participantsKey)

        db
            .collection("conversations")
            .document(deterministicId)
            .getDocument { [weak self] snap, err in
                guard let self else { return }
                if let err = err {
                    print("[ChatVM] deterministic id lookup error → \(err)")
                    self.lookupByIdsOrLegacy(currentUid: currentUid)
                    return
                }
                if let snap, snap.exists {
                    self.conversationId = deterministicId
                    print("[ChatVM] found conversation via deterministic id")
                    // Prefer cached messages for this deterministic key before attaching
                    self.loadCachedMessagesIfNeeded(cacheKey: deterministicId)
                    self.attach(to: deterministicId)
                } else {
                    // Try indexed query by ids, then legacy fallbacks
                    self.lookupByIdsOrLegacy(currentUid: currentUid)
                }
            }
    }

    private func lookupByIdsOrLegacy(currentUid: String) {
        let db = Firestore.firestore()
        // Attempt new shape query (requires index). If that fails or is empty, fall back to legacy.
        db
            .collection("conversations")
            .whereField("humanId", isEqualTo: currentUid)
            .whereField("cloneOwnerId", isEqualTo: targetUser.id)
            .getDocuments { [weak self] snap, err in
                guard let self else { return }
                if let doc = snap?.documents.first {
                    self.conversationId = doc.documentID
                    print("[ChatVM] found conversation id=\(doc.documentID) via humanId+cloneOwnerId")
                    self.attach(to: doc.documentID)
                    return
                }
                if let err = err { print("[ChatVM] ids query error (will try legacy) → \(err)") }
                self.lookupLegacyConversation(currentUid: currentUid)
            }
    }

    private func lookupLegacyConversation(currentUid: String) {
        let db = Firestore.firestore()
        let participants = [currentUid, targetUser.id].sorted()
        db
            .collection("conversations")
            .whereField("participants", isEqualTo: participants)
            .getDocuments { [weak self] snap, err in
                guard let self else { return }
                if let doc = snap?.documents.first {
                    self.conversationId = doc.documentID
                    print("[ChatVM] found legacy conversation id=\(doc.documentID) via participants==")
                    self.attach(to: doc.documentID)
                    return
                }
                // Fallback: some environments stored participants without stable ordering.
                db
                    .collection("conversations")
                    .whereField("participants", arrayContains: currentUid)
                    .getDocuments { [weak self] snap2, err2 in
                        guard let self else { return }
                        if let err2 = err2 {
                            print("[ChatVM] legacy fallback contains error → \(err2)")
                            self.messages = []
                            return
                        }
                        let doc = snap2?.documents.first { d in
                            let arr = d["participants"] as? [String] ?? []
                            return arr.contains(self.targetUser.id)
                        }
                        if let doc {
                            self.conversationId = doc.documentID
                            print("[ChatVM] found legacy conversation id=\(doc.documentID) via fallback contains lookup")
                            self.attach(to: doc.documentID)
                        } else {
                            print("[ChatVM] no existing conversation yet (empty chat) after legacy fallbacks")
                            self.messages = []
                        }
                    }
            }
    }

    private func attach(to conversationId: String) {
        listener?.remove()
        listener = Firestore.firestore()
            .collection("conversations")
            .document(conversationId)
            .collection("messages")
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { [weak self] snapshot, err in
                if let err = err { print("[ChatVM] messages listener error → \(err)") }
                guard let self, let snap = snapshot else { return }
                let msgs: [ChatMessage] = snap.documents.compactMap { d in
                    let data = d.data()
                    let ts = data["createdAt"] as? Timestamp
                    let audioDict = data["audio"] as? [String: Any]
                    let status = audioDict?["status"] as? String
                    let storagePath = audioDict?["storagePath"] as? String
                    let contentType = audioDict?["contentType"] as? String
                    // Some older docs might not have explicit id field
                    return ChatMessage(
                        id: (data["id"] as? String)?.isEmpty == false ? (data["id"] as! String) : d.documentID,
                        role: data["role"] as? String ?? "user",
                        content: data["content"] as? String ?? "",
                        senderId: data["senderId"] as? String ?? "",
                        type: data["type"] as? String ?? "text",
                        createdAt: ts?.dateValue(),
                        audioStatus: status,
                        audioStoragePath: storagePath,
                        audioContentType: contentType
                    )
                }
                print("[ChatVM] received messages=\(msgs.count)")
                self.messages = msgs
                // Persist latest messages to cache
                self.persistMessagesToCache(msgs, cacheKey: conversationId)
                for m in msgs where m.role == "assistant" {
                    if m.audioStatus == "ready" {
                        self.fetchAudioIfNeeded(for: m)
                    } else if m.audioStoragePath == nil {
                        // Fallback: attempt to fetch audio by conventional path if backend attached no audio field
                        self.attemptFetchAudioByConvention(for: m)
                    }
                }
            }
    }

    func send() async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard Auth.auth().currentUser?.uid != nil else { return }
        sending = true
        defer { sending = false }

        do {
            let result = try await functions
                .httpsCallable("sendChatMessage")
                .call(["message": text, "targetUserId": targetUser.id])
            if let dict = result.data as? [String: Any],
               let cid  = dict["conversationId"] as? String {
                self.conversationId = cid
                print("[ChatVM] send OK → conversationId=\(cid)")
                // Immediately append a local echo if backend returns message doc
                if let msgDict = dict["message"] as? [String: Any] {
                    let ts = (msgDict["createdAt"] as? Timestamp)?.dateValue()
                    let new = ChatMessage(
                        id: (msgDict["id"] as? String) ?? UUID().uuidString,
                        role: msgDict["role"] as? String ?? "user",
                        content: msgDict["content"] as? String ?? text,
                        senderId: msgDict["senderId"] as? String ?? (Auth.auth().currentUser?.uid ?? ""),
                        type: msgDict["type"] as? String ?? "text",
                        createdAt: ts,
                        audioStatus: nil,
                        audioStoragePath: nil,
                        audioContentType: nil
                    )
                    messages.append(new)
                    persistMessagesToCache(messages, cacheKey: cid)
                }
                attach(to: cid)
            } else {
                print("[ChatVM] send OK but response missing conversationId")
            }
            await MainActor.run { self.inputText = "" }
        } catch {
            // Keep simple: just print; UI can show error later if needed
            print("sendChatMessage error → \(error)")
        }
    }

    // MARK: - Helpers
    static func makeConversationId(_ a: String, _ b: String) -> String {
        // Not used when lookup/querying. Kept for reference/testing only.
        return [a, b].sorted().joined(separator: "_")
    }

    // MARK: - Audio handling
    func fetchAudioIfNeeded(for message: ChatMessage) {
        guard message.role == "assistant",
              message.audioStatus == "ready",
              let path = message.audioStoragePath,
              !path.isEmpty else { return }

        if audioLocalURLs[message.id] != nil { return }
        if audioIsFetching[message.id] == true { return }

        audioIsFetching[message.id] = true
        let ref = Storage.storage().reference(withPath: path)

        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("tts-\(message.id).mp3")

        ref.write(toFile: tmpURL) { [weak self] url, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.audioIsFetching[message.id] = false
                if let error = error {
                    print("[ChatVM] audio download failed for \(message.id) → \(error)")
                    return
                }
                if let url = url {
                    self.audioLocalURLs[message.id] = url
                } else {
                    self.audioLocalURLs[message.id] = tmpURL
                }
                // Precompute duration for UI labels
                if let fileURL = self.audioLocalURLs[message.id] {
                    let asset = AVURLAsset(url: fileURL)
                    let seconds = CMTimeGetSeconds(asset.duration)
                    if seconds.isFinite {
                        self.audioDurationByMessageId[message.id] = max(0, seconds)
                    }
                }
            }
        }
    }

    func isAudioProcessing(for message: ChatMessage) -> Bool {
        return message.role == "assistant" && message.audioStatus == "processing"
    }

    func isAudioFetching(for message: ChatMessage) -> Bool {
        return message.role == "assistant" && (audioIsFetching[message.id] ?? false)
    }

    func hasPlayableAudio(for message: ChatMessage) -> Bool {
        return message.role == "assistant" && audioLocalURLs[message.id] != nil
    }

    private func attemptFetchAudioByConvention(for message: ChatMessage) {
        // Only try if we know the conversation id and nothing has been fetched yet
        guard let cid = conversationId, message.role == "assistant", audioLocalURLs[message.id] == nil else { return }
        let path = "conversations/\(cid)/audio/\(message.id).mp3"
        let ref = Storage.storage().reference(withPath: path)

        // Check if the object exists by fetching metadata, then download
        ref.getMetadata { [weak self] meta, error in
            guard let self else { return }
            if let _ = meta {
                // Proceed to download
                let tmpURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("tts-\(message.id).mp3")
                ref.write(toFile: tmpURL) { [weak self] url, err in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        if let err = err {
                            print("[ChatVM] audio conventional download failed for \(message.id) → \(err)")
                            return
                        }
                        self.audioLocalURLs[message.id] = url ?? tmpURL
                        // Precompute duration for UI labels
                        if let fileURL = self.audioLocalURLs[message.id] {
                            let asset = AVURLAsset(url: fileURL)
                            let seconds = CMTimeGetSeconds(asset.duration)
                            if seconds.isFinite {
                                self.audioDurationByMessageId[message.id] = max(0, seconds)
                            }
                        }
                    }
                }
            } else if let error = error {
                // Object likely doesn't exist; avoid noisy logs
                let nsErr = error as NSError
                if nsErr.domain != StorageErrorDomain || nsErr.code != StorageErrorCode.objectNotFound.rawValue {
                    print("[ChatVM] audio metadata not found for conventional path → \(error.localizedDescription)")
                }
            }
        }
    }

    func isPlaying(message: ChatMessage) -> Bool {
        return currentlyPlayingMessageId == message.id
    }

    func togglePlay(for message: ChatMessage) {
        guard let url = audioLocalURLs[message.id] else {
            if message.audioStatus == "ready" { fetchAudioIfNeeded(for: message) }
            return
        }

        if playerMessageId == message.id, let player = audioPlayer {
            if player.isPlaying {
                player.pause()
                stopPlaybackUpdates()
                currentlyPlayingMessageId = nil
            } else {
                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playback, mode: .default)
                    try session.setActive(true)
                } catch {}
                player.play()
                currentlyPlayingMessageId = message.id
                startPlaybackUpdates(for: message.id)
            }
            return
        }

        if let currentId = currentlyPlayingMessageId, currentId != message.id {
            audioPlayer?.stop()
            stopPlaybackUpdates()
            currentlyPlayingMessageId = nil
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.isMeteringEnabled = true
            playerMessageId = message.id
            // Cache duration for labels
            if let player = audioPlayer {
                audioDurationByMessageId[message.id] = max(0, player.duration)
            }
            audioPlayer?.play()
            currentlyPlayingMessageId = message.id
            startPlaybackUpdates(for: message.id)
        } catch {
            print("[ChatVM] playback failed → \(error)")
        }
    }
}

extension ChatViewModel: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if let currentId = currentlyPlayingMessageId {
            playbackProgressByMessageId[currentId] = 1.0
            playbackLevelByMessageId[currentId] = 0
        }
        stopPlaybackUpdates()
        currentlyPlayingMessageId = nil
        playerMessageId = nil
    }
}

// MARK: - Playback progress and metering
extension ChatViewModel {
    func playbackProgress(for message: ChatMessage) -> Double {
        return playbackProgressByMessageId[message.id] ?? 0
    }

    func currentLevel(for message: ChatMessage) -> CGFloat {
        return playbackLevelByMessageId[message.id] ?? 0
    }

    func duration(for message: ChatMessage) -> TimeInterval {
        return audioDurationByMessageId[message.id] ?? 0
    }

    func currentTime(for message: ChatMessage) -> TimeInterval {
        let p = playbackProgress(for: message)
        let d = duration(for: message)
        if d > 0 { return p * d }
        return 0
    }

    func formattedTime(_ time: TimeInterval) -> String {
        let total = Int(max(0, time).rounded())
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    private func startPlaybackUpdates(for messageId: String) {
        stopPlaybackUpdates()
        playbackUpdateTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard let player = self.audioPlayer, self.currentlyPlayingMessageId == messageId else { return }
            player.updateMeters()
            let power = player.averagePower(forChannel: 0) // -160..0 dB
            let linear = max(0, min(1, pow(10.0, power / 20.0)))
            self.playbackLevelByMessageId[messageId] = CGFloat(linear)
            if player.duration > 0 {
                self.playbackProgressByMessageId[messageId] = max(0, min(1, player.currentTime / player.duration))
            } else {
                self.playbackProgressByMessageId[messageId] = 0
            }
        }
        RunLoop.main.add(playbackUpdateTimer!, forMode: .common)
    }

    private func stopPlaybackUpdates() {
        playbackUpdateTimer?.invalidate()
        playbackUpdateTimer = nil
    }
}

// MARK: - Scrubbing
extension ChatViewModel {
    func seek(to progress: Double, for message: ChatMessage) {
        let clamped = max(0, min(1, progress))
        guard let url = audioLocalURLs[message.id] else { return }

        do {
            if audioPlayer == nil || playerMessageId != message.id {
                audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer?.delegate = self
                audioPlayer?.isMeteringEnabled = true
                playerMessageId = message.id
                audioPlayer?.prepareToPlay()
                if let player = audioPlayer {
                    audioDurationByMessageId[message.id] = max(0, player.duration)
                }
            }
            guard let player = audioPlayer else { return }
            let duration = max(0, player.duration)
            player.currentTime = clamped * duration
            playbackProgressByMessageId[message.id] = duration > 0 ? player.currentTime / duration : clamped
            if currentlyPlayingMessageId == message.id {
                player.updateMeters()
                let power = player.averagePower(forChannel: 0)
                let linear = max(0, min(1, pow(10.0, power / 20.0)))
                playbackLevelByMessageId[message.id] = CGFloat(linear)
            } else {
                playbackLevelByMessageId[message.id] = 0
            }
        } catch {
            print("[ChatVM] seek failed → \(error)")
        }
    }
}

// MARK: - Local cache
extension ChatViewModel {
    private func cacheURL(forKey key: String) -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("chatCache-\(key).json")
    }

    private func loadCachedMessagesIfNeeded(cacheKey: String) {
        if hasLoadedCacheOnce { return }
        hasLoadedCacheOnce = true
        let url = cacheURL(forKey: cacheKey)
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([ChatMessage].self, from: data)
            print("[ChatVM] loaded \(decoded.count) cached messages for key=\(cacheKey)")
            self.messages = decoded
            for m in decoded where m.role == "assistant" {
                if m.audioStatus == "ready" { self.fetchAudioIfNeeded(for: m) }
            }
        } catch {
            // No cache or failed decode; ignore
        }
    }

    private func persistMessagesToCache(_ messages: [ChatMessage], cacheKey: String?) {
        let key: String
        if let cacheKey { key = cacheKey }
        else if let currentUid = Auth.auth().currentUser?.uid {
            key = ChatViewModel.makeConversationId(currentUid, targetUser.id)
        } else {
            return
        }
        let url = cacheURL(forKey: key)
        do {
            let data = try JSONEncoder().encode(messages)
            try data.write(to: url, options: .atomic)
        } catch {
            print("[ChatVM] cache write failed for key=\(key) → \(error)")
        }
    }
}

@MainActor
final class UserDirectoryViewModel: ObservableObject {
    @Published var users: [DirectoryUser] = []
    private var listener: ListenerRegistration?
    private var hasStarted = false

    func start() {
        if hasStarted { return }
        hasStarted = true
        guard let currentUid = Auth.auth().currentUser?.uid else {
            print("[DirectoryVM] start() aborted → no current user")
            return
        }
        print("[DirectoryVM] start() for uid=\(currentUid)")
        listener?.remove()
        let db = Firestore.firestore()
        listener = db
            .collection("users")
            .addSnapshotListener { [weak self] snapshot, err in
                if let err = err {
                    print("[DirectoryVM] listener error → \(err)")
                }
                guard let self, let snap = snapshot else {
                    print("[DirectoryVM] listener snapshot is nil")
                    return
                }
                print("[DirectoryVM] users snapshot count=\(snap.documents.count) fromCache=\(snap.metadata.isFromCache)")
                let list: [DirectoryUser] = snap.documents.compactMap { d in
                    let uid = d.documentID
                    guard uid != currentUid else { return nil }
                    let first = d.data()["firstName"] as? String ?? ""
                    let last  = d.data()["lastName"]  as? String ?? ""
                    let name  = (first + " " + last).trimmingCharacters(in: .whitespaces)
                    let friendsCount = d.data()["friendsCount"] as? Int ?? 0
                    let isOnline = d.data()["isOnline"] as? Bool ?? false
                    let avatarStr = d.data()["avatarURL"] as? String
                    let url = avatarStr.flatMap { URL(string: $0) }
                    return DirectoryUser(id: uid,
                                         displayName: name.isEmpty ? "User" : name,
                                         avatarURL: url,
                                         isOnline: isOnline,
                                         friendsCount: friendsCount)
                }
                self.users = list.sorted { $0.displayName < $1.displayName }
                print("[DirectoryVM] mapped users=\(self.users.count)")
            }
    }

    deinit { listener?.remove() }
}


