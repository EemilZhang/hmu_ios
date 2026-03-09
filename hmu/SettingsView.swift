import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions

enum CloneAudience: String, CaseIterable, Identifiable {
    case school, friends
    var id: String { rawValue }
    var title: String {
        switch self {
        case .school: return "Anyone in my school"
        case .friends: return "Only my friends"
        }
    }
}

struct SettingsView: View {
    @Binding var path: [Route]
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var vm: RegistrationViewModel
    @StateObject private var friendsVM = FriendsViewModel()

    @State private var audience: CloneAudience = .school
    @State private var showBlocked = false
    @State private var isDeleting = false
    @State private var hasLoadedPrivacy = false
    @State private var isPerformingDeletion = false
    @State private var showDeletionError = false
    @State private var deletionErrorMessage = ""

    var body: some View {
        ZStack(alignment: .top) {
            Color("MainBackground").ignoresSafeArea()

            // Whole sheet (header + content) sits on white rounded background
            VStack(spacing: 0) {
                header
                content
            }
            .background(
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .fill(Color.white)
                    .ignoresSafeArea()
            )

            // Deletion overlay
            if isPerformingDeletion {
                Color.black.opacity(0.25).ignoresSafeArea()
                VStack(spacing: 12) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle())
                    Text("Deleting your account…")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.black)
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white)
                )
                .shadow(color: .black.opacity(0.15), radius: 12, x: 0, y: 6)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Delete account?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("Delete my account", role: .destructive) { Task { await deleteAccount() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently remove your account and data.")
        }
        .alert("Couldn’t delete account", isPresented: $showDeletionError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deletionErrorMessage)
        }
        .task {
            await loadPrivacy()
            friendsVM.start()
        }
        .onChange(of: audience) { Task { await persistPrivacy() } }
        .sheet(isPresented: $showBlocked) {
            BlockedUsersView()
                .environmentObject(friendsVM)
        }
    }
}

private extension SettingsView {
    var header: some View {
        HStack {
            Button(action: { dismiss() }) {
                ZStack {
                    Circle().fill(Color.white)
                        .frame(width: 36, height: 36)
                        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                }
            }
            Spacer()
            Text("Settings")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.black)
            Spacer()
            Color.clear.frame(width: 36, height: 36) // keep title centered
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    var content: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Who can talk to my clone
                VStack(alignment: .leading, spacing: 12) {
                    Text("Who can talk to my clone…")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    audiencePicker
                }

                // Block
                VStack(alignment: .leading, spacing: 12) {
                    Text("Block someone")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    navigationRow(title: "Blocked users (\(friendsVM.blocked.count))", action: { showBlocked = true })
                }

                // Account
                VStack(alignment: .leading, spacing: 12) {
                    Text("Account")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    Button(action: { handleSignOut() }) {
                        HStack {
                            Text("Sign out")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.black)
                            Spacer()
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundColor(.black.opacity(0.6))
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(Color(.systemGray6))
                        )
                    }
                }

                // Improve your clone
                /*
                VStack(alignment: .leading, spacing: 12) {
                    Text("Improve your clone")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    VStack(spacing: 12) {
                        integrationRow(icon: "play.rectangle.fill", iconColor: .red, name: "Youtube", connected: false)
                        integrationRow(icon: "camera.fill", iconColor: .pink, name: "Instagram", connected: true)
                        integrationRow(icon: "f.circle.fill", iconColor: Color.blue, name: "Facebook", connected: false)
                        integrationRow(icon: "music.note", iconColor: .black, name: "TikTok", connected: false)
                        integrationRow(icon: "bolt.fill", iconColor: .yellow, name: "Snapchat", connected: false)
                    }
                }
                 */

                /*
                // Request a feature
                VStack(alignment: .leading, spacing: 12) {
                    Text("Request a feature")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    navigationRow(title: "We’d love to hear your suggestion!", action: { })
                }
                 */

                // Danger zone
                VStack(alignment: .leading, spacing: 12) {
                    Text("Danger zone")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                    Button(action: { isDeleting = true }) {
                        HStack {
                            Text("Delete my account")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(Color.red)
                            Spacer()
                            Image(systemName: "trash")
                                .foregroundColor(Color.red)
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(Color.red.opacity(0.12))
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        // Background is applied to the whole sheet in parent VStack
    }

    var audiencePicker: some View {
        HStack(spacing: 0) {
            ForEach(CloneAudience.allCases) { opt in
                Button(action: { withAnimation(.spring(response: 0.25)) { audience = opt } }) {
                    Text(opt.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(audience == opt ? .white : .black.opacity(0.6))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(audience == opt ? Color("MainAccent") : Color.clear)
                        )
                }
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.systemGray6))
        )
    }

    func navigationRow(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .foregroundColor(.black)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(.black.opacity(0.35))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.systemGray6))
            )
        }
    }

    func integrationRow(icon: String, iconColor: Color, name: String, connected: Bool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color(.systemGray6))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .foregroundColor(iconColor)
            }
            Text(name)
                .foregroundColor(.black)
            Spacer()
            if connected {
                Text("Connected")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.systemGray5))
                    )
            } else {
                Button(action: {}) {
                    Text("Connect")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color("MainAccent"))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.systemGray6))
        )
    }

    func deleteAccount() async {
        await MainActor.run { isPerformingDeletion = true }
        await vm.deleteAccountAndData()

        await MainActor.run {
            isPerformingDeletion = false
            // Consider success if Firebase user is nil (signed out) and VM has been reset
            let isSignedOut = Auth.auth().currentUser == nil
            let vmCleared = vm.firstName.isEmpty
            if isSignedOut && vmCleared {
                // Ensure we leave Settings and land on onboarding
                dismiss()
                path.removeAll()
            } else {
                deletionErrorMessage = "Something went wrong deleting your account. Please try again."
                showDeletionError = true
            }
        }
    }

    // MARK: - Privacy persistence
    func loadPrivacy() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        do {
            let snap = try await Firestore.firestore().collection("users").document(uid).getDocument()
            if let value = snap.get("privacy") as? String,
               let parsed = CloneAudience(rawValue: value) {
                audience = parsed
            }
        } catch { }
        hasLoadedPrivacy = true
    }

    func persistPrivacy() async {
        guard hasLoadedPrivacy else { return }
        guard let uid = Auth.auth().currentUser?.uid else { return }
        do {
            try await Firestore.firestore().collection("users").document(uid).setData(["privacy": audience.rawValue], merge: true)
        } catch { }
    }

    func handleSignOut() {
        vm.signOut()
        dismiss()
        path.removeAll()
    }
}

#Preview {
    PreviewScaffold {
        SettingsView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}


