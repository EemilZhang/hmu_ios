import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import Contacts
import UIKit

private enum FriendsSegment: Int, CaseIterable, Identifiable {
    case find, requests
    var id: Int { rawValue }
    var title: String { self == .find ? "Find Friends" : "Friend Requests" }
}

@MainActor
final class FriendsViewModel: ObservableObject {
    @Published var incoming: Set<String> = []
    @Published var outgoing: Set<String> = []
    @Published var friends: Set<String> = []
    @Published var friendsCount: Int = 0
    @Published var blocked: Set<String> = []
    @Published var processingUserIds: Set<String> = []
    private var listener: ListenerRegistration?
    private let functions = Functions.functions()

    func start() {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        listener?.remove()
        listener = Firestore.firestore().collection("users").document(uid)
            .addSnapshotListener { [weak self] snap, _ in
                guard let self, let d = snap?.data() else { return }
                let inc  = d["friendRequestsIncoming"] as? [String] ?? []
                let out  = d["friendRequestsOutgoing"] as? [String] ?? []
                let fr   = d["friends"] as? [String] ?? []
                let blk  = d["blocked"] as? [String] ?? []
                let cnt  = d["friendsCount"] as? Int ?? fr.count
                DispatchQueue.main.async {
                    self.incoming = Set(inc)
                    self.outgoing = Set(out)
                    self.friends  = Set(fr)
                    self.blocked  = Set(blk)
                    self.friendsCount = cnt
                }
            }
    }

    deinit { listener?.remove() }

    func sendRequest(to otherUid: String) async {
        guard !processingUserIds.contains(otherUid), !outgoing.contains(otherUid), !friends.contains(otherUid), !blocked.contains(otherUid) else { return }
        processingUserIds.insert(otherUid)
        // Optimistic update; snapshot listener will reconcile
        outgoing.insert(otherUid)
        do {
            _ = try await functions.httpsCallable("sendFriendRequest").call(["toUid": otherUid])
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            // Revert optimistic change on failure
            outgoing.remove(otherUid)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        processingUserIds.remove(otherUid)
    }

    func block(user otherUid: String) async {
        guard !processingUserIds.contains(otherUid), !blocked.contains(otherUid) else { return }
        processingUserIds.insert(otherUid)
        // Optimistic: add to blocked and remove from incoming/outgoing/friends
        blocked.insert(otherUid)
        incoming.remove(otherUid)
        outgoing.remove(otherUid)
        friends.remove(otherUid)
        do {
            _ = try await functions.httpsCallable("blockUser").call(["otherUid": otherUid])
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            // Revert optimistic
            blocked.remove(otherUid)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        processingUserIds.remove(otherUid)
    }

    func unblock(user otherUid: String) async {
        guard !processingUserIds.contains(otherUid), blocked.contains(otherUid) else { return }
        processingUserIds.insert(otherUid)
        // Optimistic: remove from blocked
        blocked.remove(otherUid)
        do {
            _ = try await functions.httpsCallable("unblockUser").call(["otherUid": otherUid])
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            // Revert optimistic
            blocked.insert(otherUid)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        processingUserIds.remove(otherUid)
    }

    func accept(from otherUid: String) async {
        // Prevent duplicate taps and ignore if not actually incoming
        guard !processingUserIds.contains(otherUid), incoming.contains(otherUid) else { return }
        processingUserIds.insert(otherUid)
        let revertNeeded = incoming.contains(otherUid)
        // Optimistic UI update so the row disappears immediately
        incoming.remove(otherUid)
        do {
            _ = try await functions.httpsCallable("respondToFriendRequest").call(["fromUid": otherUid, "accept": true])
            friends.insert(otherUid)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            // Revert optimistic change on failure
            if revertNeeded { incoming.insert(otherUid) }
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        processingUserIds.remove(otherUid)
    }

    func decline(from otherUid: String) async {
        // Prevent duplicate taps and ignore if not actually incoming
        guard !processingUserIds.contains(otherUid), incoming.contains(otherUid) else { return }
        processingUserIds.insert(otherUid)
        let revertNeeded = incoming.contains(otherUid)
        // Optimistic UI update so the row disappears immediately
        incoming.remove(otherUid)
        do {
            _ = try await functions.httpsCallable("respondToFriendRequest").call(["fromUid": otherUid, "accept": false])
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            // Revert optimistic change on failure
            if revertNeeded { incoming.insert(otherUid) }
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        processingUserIds.remove(otherUid)
    }
}

struct AddFriendsView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @StateObject private var directoryVM = UserDirectoryViewModel()
    @StateObject private var friendsVM = FriendsViewModel()

    @State private var segment: FriendsSegment = .find
    @State private var searchText = ""
    @State private var invited: Set<String> = []
    @FocusState private var isSearchFocused: Bool
    @State private var phoneContacts: [PhoneContact] = []
    @State private var showingShare = false
    @State private var shareText = "Join me on HMU!"

    var body: some View {
        ZStack(alignment: .top) {

            VStack(spacing: 0) {
                headerCard
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                segmentBar
                    .padding(.horizontal, 24)
                    .padding(.top, 12)

                // Main white content
                ZStack(alignment: .top) {
                    Color.white
                        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                        .ignoresSafeArea(edges: .bottom)

					ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            if segment == .find { findFriendsList } else { requestsList }
                        }
                        .padding(.top, 20)
					}
					.scrollDismissesKeyboard(.immediately)
					.refreshable {
						if vm.contactsGranted {
							await loadContacts()
						}
					}
                }
                .contentShape(Rectangle())
                .onTapGesture { isSearchFocused = false }
                .padding(.top, 22)
                .padding(.horizontal, 4)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isSearchFocused = false }
        .onAppear {
			directoryVM.start(); friendsVM.start()
			if vm.contactsGranted {
				// Show cached contacts immediately, then refresh if needed
				loadContactsFromCache()
				if phoneContacts.isEmpty || contactsCacheIsStale() {
					Task { await loadContacts() }
				}
			}
        }
        .safeAreaInset(edge: .bottom) {
            // Extra space so the last contact isn't hidden behind the custom tab bar
            Color.clear.frame(height: 96)
        }
    }
}

private extension AddFriendsView {
    var headerCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.white)
                    .frame(width: 52, height: 52)
                if let img = vm.profileImage {
                    Image(uiImage: img)
                        .resizable().scaledToFill()
                        .frame(width: 46, height: 46)
                        .clipShape(Circle())
                } else if let url = vm.avatarURL {
                    CachedAsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(width: 46, height: 46)
                    .clipShape(Circle())
                } else {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 44))
                        .foregroundColor(.black.opacity(0.6))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(vm.firstName) \(vm.lastName)".trimmingCharacters(in: .whitespaces))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                let school = vm.school.isEmpty ? "" : vm.school
                let grade = vm.grade != nil ? " · Grade \(vm.grade!)" : ""
                Text("\(school)\(grade) · \(friendsVM.friendsCount) Friends")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
            }
            Spacer()
        }
    }

    var segmentBar: some View {
        HStack(spacing: 16) {
            segmentButton(.find)
                .frame(maxWidth: .infinity)
            segmentButton(.requests)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func segmentButton(_ s: FriendsSegment) -> some View {
        Button { segment = s } label: {
            HStack(spacing: 8) {
                if s == .find { Image(systemName: "magnifyingglass") }
                Text(s.title + (s == .requests ? " (\(friendsVM.incoming.count))" : ""))
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(segment == s ? .white : .white.opacity(0.9))
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(
                Capsule().fill(segment == s ? Color("MainAccent") : Color.clear)
            )
            .overlay(
                Capsule().stroke(segment == s ? Color.clear : Color.white.opacity(0.35), lineWidth: 1)
            )
        }
    }

    var findFriendsList: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Search bar
            HStack {
                TextField("Search by name...", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($isSearchFocused)
                Image(systemName: "magnifyingglass")
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 64).fill(Color(.systemGray6)))
            .padding(.horizontal, 20)

            // Contacts on HMU
            VStack(alignment: .leading, spacing: 8) {
                Text("Contacts on HMU")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)

                ForEach(filteredUsers.prefix(6)) { user in
                    Divider().padding(.leading, 84)
                        .padding(.top, -8)
                    userRow(user: user, button: {
                        if friendsVM.outgoing.contains(user.id) || friendsVM.friends.contains(user.id) {
                            Text(friendsVM.friends.contains(user.id) ? "Friends" : "Requested")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16).padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 18).fill(Color(.systemGray5)))
                        } else {
                            Button { Task { await friendsVM.sendRequest(to: user.id) } } label: {
                                Text("+ Add")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(Color("MainAccent")).clipShape(Capsule())
                            }
                        }
                    })
                }
            }

            // People you should invite (app-generated suggestions placeholder)
            VStack(alignment: .leading, spacing: 8) {
                Text("People You Should Invite")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)

                ForEach(filteredUsers.dropFirst(6).prefix(5)) { user in
                    Divider().padding(.leading, 84)
                        .padding(.top, -8)
                    userRow(user: user, button: {
                        if invited.contains(user.id) {
                            Text("Invited")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16).padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 18).fill(Color(.systemGray5)))
                        } else {
                            Button { invited.insert(user.id) } label: {
                                Text("+ Invite")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(Color("MainAccent")).clipShape(Capsule())
                            }
                        }
                    })
                }
            }

            // Contacts section
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Your Contacts")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                    Spacer()
                    if !vm.contactsGranted {
                        Button("Allow") {
                            vm.requestContacts()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
					if vm.contactsGranted {
						loadContactsFromCache()
						if phoneContacts.isEmpty || contactsCacheIsStale() {
							Task { await loadContacts() }
						}
					}
                            }
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color("MainAccent")).clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 20)

                if vm.contactsGranted {
                    ForEach(filteredPhoneContacts) { c in
                        Divider().padding(.leading, 84).padding(.top, -8)
                        HStack(spacing: 16) {
                            avatar(image: c.photo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.displayName)
                                    .font(.system(size: 18, weight: .semibold))
                                if let phone = c.primaryPhone { Text(phone).foregroundColor(.secondary).font(.system(size: 13)) }
                            }
                            Spacer()
                            Button { invite(contact: c) } label: {
                                Text(invited.contains(c.id) ? "Invited" : "+ Invite")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(invited.contains(c.id) ? .black : .white)
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(invited.contains(c.id) ? Color(.systemGray5) : Color("MainAccent"))
                                    .clipShape(Capsule())
                            }
                            .disabled(invited.contains(c.id))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                    }
                    .sheet(isPresented: $showingShare) {
                        ActivityView(activityItems: [shareText])
                    }
                }
            }
            Spacer(minLength: 16)
        }
    }

    var requestsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(incomingUsers) { user in
                HStack(spacing: 16) {
                    avatar(url: user.avatarURL)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.displayName)
                            .font(.system(size: 18, weight: .semibold))
                        Text("MVGHS · Grade 11")
                            .foregroundColor(.secondary)
                            .font(.system(size: 13))
                    }
                    Spacer()
                    Button { Task { await friendsVM.accept(from: user.id) } } label: {
                        Image(systemName: "checkmark")
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.green.opacity(0.85)))
                    }
                    .disabled(friendsVM.processingUserIds.contains(user.id))
                    Button { Task { await friendsVM.decline(from: user.id) } } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.red.opacity(0.85)))
                    }
                    .disabled(friendsVM.processingUserIds.contains(user.id))
                    Button { Task { await friendsVM.block(user: user.id) } } label: {
                        Image(systemName: "hand.raised.fill")
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.black.opacity(0.85)))
                    }
                    .disabled(friendsVM.processingUserIds.contains(user.id))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                Divider().padding(.leading, 84)
            }
            if incomingUsers.isEmpty {
                VStack { Spacer(); Text("No requests").foregroundColor(.secondary); Spacer() }
            }
        }
    }

    func userRow(user: DirectoryUser, @ViewBuilder button: () -> some View) -> some View {
        HStack(spacing: 16) {
            avatar(url: user.avatarURL)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.system(size: 18, weight: .semibold))
                Text("MVGHS · Grade 11")
                    .foregroundColor(.secondary)
                    .font(.system(size: 13))
            }
            Spacer()
            button()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    func avatar(url: URL?) -> some View {
        ZStack {
            Circle().fill(Color(.systemGray6)).frame(width: 52, height: 52)
            if let url {
                CachedAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView()
                }
                .frame(width: 52, height: 52).clipShape(Circle())
            } else {
                Image(systemName: "person.fill").foregroundColor(.gray)
            }
        }
    }

    func avatar(image: UIImage?) -> some View {
        ZStack {
            Circle().fill(Color(.systemGray6)).frame(width: 52, height: 52)
            if let image {
                Image(uiImage: image)
                    .resizable().scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill").foregroundColor(.gray)
            }
        }
    }

    var filteredUsers: [DirectoryUser] {
        let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let list = directoryVM.users
            .filter { !friendsVM.friends.contains($0.id) }
            .filter { !friendsVM.blocked.contains($0.id) }
        guard !needle.isEmpty else { return list }
        return list.filter { $0.displayName.lowercased().contains(needle) }
    }

    var filteredPhoneContacts: [PhoneContact] {
        let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return phoneContacts }
        let digitsOnly = needle.filter { $0.isNumber }
        return phoneContacts.filter { contact in
            let nameMatch = contact.displayName.lowercased().contains(needle)
            let phoneDigits = (contact.primaryPhone ?? "").filter { $0.isNumber }
            let phoneMatch = !digitsOnly.isEmpty && phoneDigits.contains(digitsOnly)
            return nameMatch || phoneMatch
        }
    }

    var incomingUsers: [DirectoryUser] {
        directoryVM.users
            .filter { friendsVM.incoming.contains($0.id) }
            .filter { !friendsVM.blocked.contains($0.id) }
    }
}

#Preview {
    PreviewScaffold {
        AddFriendsView().environmentObject(RegistrationViewModel())
    }
}

// MARK: - Contacts model + loader + share sheet
struct PhoneContact: Identifiable {
    let id: String
    let displayName: String
    let primaryPhone: String?
    let photo: UIImage?
}

private let contactsCacheKey = "cached_phone_contacts_v1"
private let contactsCacheDateKey = "cached_phone_contacts_v1_date"

private struct CachedPhoneContact: Codable {
	let id: String
	let displayName: String
	let primaryPhone: String?
}

extension AddFriendsView {
	func loadContactsFromCache() {
		guard let data = UserDefaults.standard.data(forKey: contactsCacheKey) else { return }
		if let cached = try? JSONDecoder().decode([CachedPhoneContact].self, from: data) {
			let mapped = cached.map { PhoneContact(id: $0.id, displayName: $0.displayName, primaryPhone: $0.primaryPhone, photo: nil) }
			phoneContacts = mapped.sorted { $0.displayName < $1.displayName }
		}
	}

	func saveContactsToCache(_ contacts: [PhoneContact]) {
		let payload = contacts.map { CachedPhoneContact(id: $0.id, displayName: $0.displayName, primaryPhone: $0.primaryPhone) }
		if let data = try? JSONEncoder().encode(payload) {
			UserDefaults.standard.set(data, forKey: contactsCacheKey)
			UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: contactsCacheDateKey)
		}
	}

	func contactsCacheIsStale(maxAge: TimeInterval = 60 * 60 * 12) -> Bool {
		let ts = UserDefaults.standard.double(forKey: contactsCacheDateKey)
		guard ts > 0 else { return true }
		return Date().timeIntervalSince1970 - ts > maxAge
	}
    func invite(contact: PhoneContact) {
        invited.insert(contact.id)
        let name = contact.displayName
        let link = "https://hmu.example.app" // replace with real invite link
        shareText = "Hey \(name.split(separator: " ").first ?? "there"), join me on HMU: \(link)"
        showingShare = true
    }

    func loadContacts() async {
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [CNContactGivenNameKey as CNKeyDescriptor,
                                       CNContactFamilyNameKey as CNKeyDescriptor,
                                       CNContactPhoneNumbersKey as CNKeyDescriptor,
                                       CNContactThumbnailImageDataKey as CNKeyDescriptor]
        let req = CNContactFetchRequest(keysToFetch: keys)
        var results: [PhoneContact] = []
        do {
            try store.enumerateContacts(with: req) { contact, _ in
                let name = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
                let phone = contact.phoneNumbers.first?.value.stringValue
                let id = contact.identifier
                let img = contact.thumbnailImageData.flatMap { UIImage(data: $0) }
                results.append(PhoneContact(id: id, displayName: name.isEmpty ? "Contact" : name, primaryPhone: phone, photo: img))
            }
        } catch { }
        results.sort { $0.displayName < $1.displayName }
        phoneContacts = results
		saveContactsToCache(results)
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}


