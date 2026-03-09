import SwiftUI
import FirebaseFirestore
import FirebaseAuth
import FirebaseMessaging

struct HomeView: View {
    // MARK: - State
    @Binding var path: [Route]
    @State private var searchText = ""
    @State private var selectedGradeTab = 10
    @State private var selectedBottomTab: BottomTab = .chat
    @EnvironmentObject var vm: RegistrationViewModel
    @State private var fcmToken: String = ""
    @State private var deepLinkUser: DirectoryUser? = nil
    @State private var myFriendsCount: Int? = nil
    
    // MARK: - Constants
    private let gradeTabs = [9, 10, 11, 12]
    private let tabBarHeight: CGFloat = 88
    
    // MARK: - Models
    enum BottomTab: Int, CaseIterable, Identifiable {
        case chat, notifications, addFriends, myClone
        
        var id: Int { rawValue }
        
        var title: String {
            switch self {
            case .chat: return "Chat"
            case .notifications: return "Notification"
            case .addFriends: return "Add Friends"
            case .myClone: return "My Clone"
            }
        }
        
        var systemImage: String {
            switch self {
            case .chat: return "star.fill"
            case .notifications: return "bell.fill"
            case .addFriends: return "plus.circle.fill"
            case .myClone: return "person.fill"
            }
        }
    }
    
    @StateObject private var directoryVM = UserDirectoryViewModel()
    
    // MARK: - Views
    var body: some View {
        ZStack(alignment: .bottom) {
       
            
            VStack(spacing: 0) {
                if selectedBottomTab == .chat {
                    header
                }
                mainContent
            }
            .ignoresSafeArea(.keyboard)
            
            BottomTabBar(height: tabBarHeight, selected: $selectedBottomTab)
        }
        .ignoresSafeArea(.keyboard) // Keep custom tab bar fixed; let keyboard slide over
        .onAppear {
            directoryVM.start()
            vm.refreshPermissions()
            Messaging.messaging().token { token, _ in
                if let t = token { fcmToken = t }
            }
        }
        // Open chat when a notification is tapped
        .onReceive(NotificationCenter.default.publisher(for: .openChat)) { note in
            guard let otherUid = (note.userInfo?["otherUid"] as? String), !otherUid.isEmpty else { return }
            Task { @MainActor in
                if let user = await fetchDirectoryUser(uid: otherUid) {
                    selectedBottomTab = .chat
                    deepLinkUser = user
                }
            }
        }
        // Present ChatView when deep link user is set
        .sheet(item: $deepLinkUser) { user in
            ChatView(targetUser: user)
        }
        .onChange(of: selectedBottomTab) { _, tab in
            if tab == .myClone { Task { await fetchFriendCount() } }
        }
    }
}

// MARK: - Sub‑components
private extension HomeView {
    var header: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Search
            HStack {
                TextField("", text: $searchText, prompt: Text("Search by name…").foregroundColor(Color.white.opacity(0.7)))
                    .foregroundColor(.white)
                    .font(.system(size: 18, weight: .medium))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Color.white.opacity(0.7))
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.white.opacity(0.18))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
            )
            
            
            // Grade tabs
xcode            HStack(spacing: 0) {
                ForEach(gradeTabs, id: \ .self) { grade in
                    GradeButton(title: "\(grade)th", isSelected: selectedGradeTab == grade) {
                        selectedGradeTab = grade
                    }
                    Spacer(minLength: 12)
                }
                GradeButton(title: "Friends", isSelected: selectedGradeTab == -1) {
                    selectedGradeTab = -1
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }
    
    @ViewBuilder
    var mainContent: some View {
        switch selectedBottomTab {
        case .chat:
            ChatUsersList(users: filteredUsers, tabBarHeight: tabBarHeight)
        case .notifications:
            ZStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Notifications")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.top, 12)

                    Text("Find out what they are saying to your voice clone")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 24)
                .padding(.top, 10)

                // White card
                VStack {
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .fill(Color.white)
                        .ignoresSafeArea(edges: .bottom)
                )
                .padding(.top, 147).padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: tabBarHeight + 8)
            }
        case .addFriends:
            AddFriendsView().environmentObject(vm)
        case .myClone:
                ZStack(alignment: .top) {
                    
                        VStack(spacing: 16) {
                            ZStack(alignment: .topTrailing) {
                    
                                NavigationLink {
                                    SettingsView(path: $path).environmentObject(vm)
                                } label: {
                                    ZStack {
                                        Circle()
                                            .strokeBorder(Color.white.opacity(0.3), lineWidth: 2)
                                            .frame(width: 44, height: 44)
                                        
                                        Image(systemName: "gearshape.fill")
                                            .foregroundColor(.white)
                                    }
                                }
                                .padding(16)


                                VStack(alignment: .leading, spacing: 14) {
                                    HStack(alignment: .center, spacing: 14) {
                                        ZStack {
                                            Circle().fill(Color.white.opacity(0.3)).frame(width: 68, height: 68)
                                            if let image = vm.profileImage {
                                                Image(uiImage: image)
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 64, height: 64)
                                                    .clipShape(Circle())
                                            } else if let url = vm.avatarURL {
                                                CachedAsyncImage(url: url) { image in
                                                    image
                                                        .resizable()
                                                        .scaledToFill()
                                                } placeholder: {
                                                    ProgressView()
                                                }
                                                .frame(width: 64, height: 64)
                                                .clipShape(Circle())
                                            } else {
                                                Image(systemName: "person.crop.circle.fill")
                                                    .font(.system(size: 60))
                                                    .foregroundColor(.gray)
                                            }
                                        }
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text("\(vm.firstName) \(vm.lastName)".trimmingCharacters(in: .whitespaces))
                                                .font(.system(size: 28, weight: .heavy))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                        
                                            if vm.grade == 0 {
                                                Text("Not currently in school")
                                                    .foregroundColor(.white)
                                                    .font(.system(size: 16, weight: .light))
                                            } else {
                                                HStack(spacing: 16) {
                                                    HStack(spacing: 6) {
                                                        Text(vm.school.isEmpty ? "School" : vm.school)
                                                            .foregroundColor(.white)
                                                            .font(.system(size: 16, weight: .light))
                                                    }
                                                    HStack(spacing: 6) {
                                                        Text(vm.grade != nil ? "Grade \(vm.grade!)" : "Grade")
                                                            .foregroundColor(.white)
                                                            .font(.system(size: 16, weight: .light))
                                                    }
                                                }
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(.trailing, 72)

                                    // Friends summary pill (inside header)
                                    HStack(spacing: 14) {
                                        ZStack {
                                            Circle().fill(Color.white.opacity(0.3)).frame(width: 48, height: 48)
                                            Image(systemName: "hand.wave.fill").foregroundColor(.white)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(myFriendsCount ?? 0)")
                                                .font(.system(size: 24, weight: .semibold))
                                                .foregroundColor(.white)
                                            Text("Friends").font(.system(size: 13, weight: .medium)).foregroundColor(Color.white.opacity(0.6))
                                        }
                                        Spacer()
                                        Button(action: { selectedBottomTab = .addFriends }) {
                                            HStack(spacing: 8) {
                                                Image(systemName: "plus")
                                                    .font(.system(size: 14, weight: .semibold))
                                                Text("Add more")
                                                    .font(.system(size: 15, weight: .medium))
                                            }
                                            .foregroundColor(Color(red: 0.859, green: 0.196, blue: 0.584))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 10)
                                            .background(Color(red: 0.988, green: 0.882, blue: 0.941))
                                            .clipShape(Capsule())
                                        }
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity)
                                    .background(
                                        RoundedRectangle(cornerRadius: 64, style: .continuous)
                                            .fill(Color.white.opacity(0.2))
                                    )
                                }
                                .padding(.horizontal, 12)
                                .padding(.top, 12)
                                .padding(.bottom, 8)
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 16)

                            // Completion card (large blue)
                            ZStack(alignment: .bottom){
                                Color.white
                                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                                    .ignoresSafeArea(edges: .bottom)
                                    .padding(.horizontal, 4)
                                
                                VStack(spacing: 18) {
                                    Text("Please come back soon\nfor more…")
                                        .multilineTextAlignment(.center)
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundColor(.black)
                                        .padding(.top, 32)
                                    Text("🥳")
                                        .font(.system(size: 112))
                                    Text("Great job!")
                                        .font(.system(size: 36, weight: .semibold))
                                        .foregroundColor(.black)
                                    Text("You’ve completed today’s questions\ntraining your clone.")
                                        .multilineTextAlignment(.center)
                                        .foregroundColor(.white.opacity(0.9))
                                        .font(.system(size: 18))
                                        .padding(.bottom, 36)
                                }
                            
                            }.safeAreaInset(edge: .bottom) {
                                Color.clear.frame(height: tabBarHeight + 8)
                            }
                        }
                    }
                }
        }
}


private extension HomeView {
    var filteredUsers: [DirectoryUser] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return directoryVM.users }
        let needle = trimmed.lowercased()
        return directoryVM.users.filter { user in
            user.displayName.lowercased().contains(needle)
        }
    }

    func fetchDirectoryUser(uid: String) async -> DirectoryUser? {
        do {
            let snap = try await Firestore.firestore().collection("users").document(uid).getDocument()
            guard snap.exists else { return DirectoryUser(id: uid, displayName: "User", avatarURL: nil, isOnline: false, friendsCount: 0) }
            let first = snap.get("firstName") as? String ?? ""
            let last  = snap.get("lastName")  as? String ?? ""
            let name  = (first + " " + last).trimmingCharacters(in: .whitespaces)
            let avatarStr = snap.get("avatarURL") as? String
            let url = avatarStr.flatMap { URL(string: $0) }
            let isOnline = snap.get("isOnline") as? Bool ?? false
            let friendsCount = snap.get("friendsCount") as? Int ?? 0
            return DirectoryUser(id: uid,
                                 displayName: name.isEmpty ? "User" : name,
                                 avatarURL: url,
                                 isOnline: isOnline,
                                 friendsCount: friendsCount)
        } catch {
            return DirectoryUser(id: uid, displayName: "User", avatarURL: nil, isOnline: false, friendsCount: 0)
        }
    }

    func fetchFriendCount() async {
        do {
            guard let uid = Auth.auth().currentUser?.uid else { return }
            let snap = try await Firestore.firestore().collection("users").document(uid).getDocument()
            let cnt = snap.get("friendsCount") as? Int
            await MainActor.run { myFriendsCount = cnt }
        } catch { }
    }
}

// MARK: - GradeButton
private struct GradeButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    private var numberPart: String {
        String(title.prefix { $0.isNumber })
    }
    private var suffixPart: String {
        let digitCount = numberPart.count
        return String(title.dropFirst(digitCount))
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                if numberPart.isEmpty {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                } else {
                    Text(numberPart)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Text(suffixPart)
                        .font(.system(size: 11, weight: .semibold))
                        .baselineOffset(6)
                        .lineLimit(1)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(isSelected ? Color(red: 1.0, green: 0.45, blue: 0.75) : Color.white.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(isSelected ? Color.white.opacity(0.0) : Color.white.opacity(0.35), lineWidth: 1)
            )
        }
    }
}

// MARK: - Chat Users List
    private struct ChatUsersList: View {
        let users: [DirectoryUser]
    let tabBarHeight: CGFloat
    
    var body: some View {
        ZStack(alignment: .top) {
            // Background that extends to the bottom of the screen
            Color.white
                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
                .padding(.horizontal, 4)
            
        

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(users) { user in
                        NavigationLink {
                            ChatView(targetUser: user)
                        } label: {
                            UserRow(user: user)
                        }
                        Divider().padding(.horizontal, 16).padding(.vertical, 4)
                    }
                }
                .padding(.top, 8) // Prevent clipping at the top
                .padding(.bottom, 8)
            }
        }
        // Extra space so content can scroll beneath the custom tab bar
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: tabBarHeight + 8)
        }
    }
}

// MARK: - User Row
    private struct UserRow: View {
        let user: DirectoryUser
    
    var body: some View {
        HStack(spacing: 16) {
                Avatar(url: user.avatarURL, isOnline: user.isOnline)
            VStack(alignment: .leading, spacing: 2) {
                    Text(user.displayName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(.black)
                    Text("\(user.friendsCount) Friends on HMU")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(Color(.systemGray6))
                    .frame(width: 36, height: 36)
                Image(systemName: "mic.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(Color(red: 0.18, green: 0.22, blue: 0.36))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

// MARK: - Avatar
    private struct Avatar: View {
        let url: URL?
        let isOnline: Bool

        var body: some View {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let url {
                        CachedAsyncImage(
                            url: url,
                            content: { image in
                                image
                                    .resizable()
                                    .scaledToFill()
                            },
                            placeholder: {
                                ZStack {
                                    Circle().fill(Color(.systemGray5))
                                    ProgressView().progressViewStyle(.circular)
                                }
                            }
                        )
                    } else {
                        ZStack {
                            Circle()
                                .fill(Color(.systemGray5))
                            Image(systemName: "person.crop.circle")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 44, height: 44)
                                .foregroundColor(.gray)
                        }
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())

                if isOnline {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color.white, lineWidth: 2))
                        .offset(x: 6, y: 6)
                }
            }
        }
    }


// MARK: - Placeholder
private struct PlaceholderView: View {
    let text: String
    var body: some View {
        VStack {
            Spacer()
            Text(text)
                .font(.headline)
                .foregroundColor(.white.opacity(0.8))
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Bottom Tab Bar
private struct BottomTabBar: View {
    let height: CGFloat
    @Binding var selected: HomeView.BottomTab
    
    var body: some View {
        HStack {
            ForEach(HomeView.BottomTab.allCases) { tab in
                VStack(spacing: 4) {
                    Image(systemName: tab.systemImage)
                        .font(.system(size: 22, weight: .bold))
                    Text(tab.title)
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(selected == tab ? .white : .white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .onTapGesture { selected = tab }
            }
        }
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(selected == .myClone ? Color(red: 1.0, green: 0.69, blue: 0.91) : Color("MainAccent"))
                .frame(height: height)
                .padding(.horizontal, 20)
        )
    }
}
#Preview {
    PreviewScaffold {
        
        HomeView(path: .constant([]))
            .environmentObject(RegistrationViewModel())

        
    }
}
