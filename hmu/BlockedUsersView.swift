import SwiftUI

struct BlockedUsersView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var friendsVM: FriendsViewModel
    @StateObject private var directoryVM = UserDirectoryViewModel()

    var body: some View {
        NavigationView {
            List(blockedUsers) { user in
                HStack(spacing: 12) {
                    avatar(url: user.avatarURL)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.displayName)
                            .font(.system(size: 16, weight: .semibold))
                        Text("Blocked")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: { Task { await friendsVM.unblock(user: user.id) } }) {
                        Text("Unblock")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color("MainAccent"))
                            .clipShape(Capsule())
                    }
                    .disabled(friendsVM.processingUserIds.contains(user.id))
                }
                .padding(.vertical, 4)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Blocked users")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                    }
                }
            }
            .onAppear { directoryVM.start() }
        }
    }

    var blockedUsers: [DirectoryUser] {
        directoryVM.users.filter { friendsVM.blocked.contains($0.id) }
    }

    func avatar(url: URL?) -> some View {
        ZStack {
            Circle().fill(Color(.systemGray6)).frame(width: 40, height: 40)
            if let url {
                CachedAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView()
                }
                .frame(width: 40, height: 40).clipShape(Circle())
            } else {
                Image(systemName: "person.fill").foregroundColor(.gray)
            }
        }
    }
}


