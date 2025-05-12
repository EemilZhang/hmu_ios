import SwiftUI
import AVFAudio

struct SuccessView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    @SceneStorage("onboardingPath") private var storedPathRaw = ""

    // UI state
    @State private var showDeleteAlert = false
    @State private var isDeleting = false
    @State private var isFetchingDemo = false

    var body: some View {
        VStack(spacing: 16) {
            if let img = vm.profileImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
            }

            Text("✅ Account Created!").font(.title)

            Group {
                Text("Name: \(vm.firstName) \(vm.lastName)")
                Text("Phone: \(vm.phoneNumber)")
                if let a = vm.age { Text("Age: \(a)") }
                if let g = vm.grade { Text("Grade: \(g)") }
                Text("School: \(vm.school)")
                if let gender = vm.gender {
                    Text("Gender: \(gender.rawValue)")
                }
            }

            if vm.voiceID != nil {
                Button {
                    Task {
                        isFetchingDemo = true
                        defer { isFetchingDemo = false }
                        do {
                            _ = try await vm.fetchDemoAudio()
                        } catch {
                            print("Fetch failed → \(error)")
                        }
                    }
                } label: {
                    HStack {
                        if isFetchingDemo {
                            ProgressView().scaleEffect(0.8)
                        }
                        Text("Get voice demo")
                    }
                }

                Button("Play voice demo") {
                    Task { await vm.playVoiceDemo() }
                }
                .disabled(isFetchingDemo || vm.demoAudioURL == nil)
            }

            Divider().padding(.vertical, 8)

            Button(role: .destructive) {
                showDeleteAlert = true
            } label: {
                Text("Delete account")
                    .frame(maxWidth: .infinity)
            }
            .disabled(isDeleting)

            if isDeleting {
                ProgressView("Deleting...").padding(.top, 4)
            }
        }
        .padding()
        .navigationBarBackButtonHidden()
        .alert("Are you sure?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                Task {
                    isDeleting = true
                    await vm.deleteAccountAndData()
                    storedPathRaw = ""
                    path.removeAll()
                    isDeleting = false
                }
            }
            Button("Cancel", role: .cancel) { }
        }
    }
}

#Preview {
    PreviewScaffold {
        SuccessView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
