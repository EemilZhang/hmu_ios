import SwiftUI
import FirebaseAuth

// MARK: - Navigation routes (simple String keys)
enum Route: String, Hashable {
    case age, permissions, grade, school, phone, fname, lname, gender, photo, voice, success
}

struct ContentView: View {
    // 🔑 Persisted navigation stack
    @SceneStorage("onboardingPath") private var storedPathRaw = ""

    // In-memory state
    @State private var path: [Route] = []
    @State private var hydrated = false           // ⬅︎ new “bootstrap done?” flag
    @StateObject private var vm = RegistrationViewModel()

    // MARK: - Custom nav-bar look
    init() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = UIColor(Color("MainBackground"))
        appearance.shadowColor = .white
        appearance.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont.boldSystemFont(ofSize: 17)
        ]

        UINavigationBar.appearance().standardAppearance   = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance    = appearance
        UINavigationBar.appearance().tintColor            = .white    // arrows & icons
    }

    // MARK: - Body
    var body: some View {
        ZStack {
            Color("MainBackground").ignoresSafeArea()

            if hydrated {
                // 👇 Main UI only appears once the VM is loaded or confirmed empty
                NavigationStack(path: $path) {
                    ZStack {
                        Color("MainBackground").ignoresSafeArea()
                        LandingView(path: $path)
                            .environmentObject(vm)
                    }
                    .navigationDestination(for: Route.self) { route in
                        ZStack {
                            Color("MainBackground").ignoresSafeArea()
                            destination(for: route)
                        }
                    }
                }
                // keep SceneStorage in-sync
                .onChange(of: path) { newValue in
                    storedPathRaw = newValue.map(\.rawValue)
                                            .joined(separator: ",")
                }
            } else {
                // 🔄 Tiny white spinner during one-time bootstrap
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .tint(.white)
            }
        }
        // 🌱 Bootstrap exactly once
        .task {
            await vm.loadExistingProfile()

            print("""
            [Bootstrap]
              uid         = \(Auth.auth().currentUser?.uid ?? "nil")
              firstName   = “\(vm.firstName)”
              storedPath  = “\(storedPathRaw)”
            """)

            let userSignedIn = Auth.auth().currentUser != nil
            let pathFromStorage: [Route] = storedPathRaw
                .split(separator: ",")
                .compactMap { Route(rawValue: String($0)) }

            if userSignedIn {
                let hasFirestoreDoc = !vm.firstName.isEmpty

                if hasFirestoreDoc {
                    if pathFromStorage.isEmpty {
                        print("[Bootstrap] → no stored path; defaulting to .success")
                        path = [.success]
                        storedPathRaw = "success"
                    } else {
                        path = pathFromStorage
                        print("[Bootstrap] → restored path \(path)")
                    }
                } else {
                    print("[Bootstrap] → user signed in but onboarding incomplete; restoring path")
                    path = pathFromStorage.isEmpty ? [.fname] : pathFromStorage
                }
            } else {
                // 😎 New behavior: if there's a path already, resume it
                if !pathFromStorage.isEmpty {
                    // Check if pathFromStorage is at the success step
                    if pathFromStorage.contains(.success) {
                        path.removeAll()
                    } else {
                        print("[Bootstrap] → not signed in but onboarding in progress; restoring path")
                        //path = pathFromStorage
                        path.removeAll()

                    }
                } else {
                    print("[Bootstrap] → no user, no path; starting from scratch")
                    path.removeAll()
                }
            }

            hydrated = true
        }
    }

    // MARK: - Destination switch
    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .age:
            AgeInputView(path: $path)
                .environmentObject(vm)
        case .permissions:
            PermissionsView(path: $path)
                .environmentObject(vm)
        case .grade:
            GradePickerView(path: $path)
                .environmentObject(vm)
        case .school:
            SchoolPickerView(path: $path)
                .environmentObject(vm)
        case .phone:
            PhoneAuthView(path: $path)
                .environmentObject(vm)
        case .fname:
            FirstNameView(path: $path)
                .environmentObject(vm)
        case .lname:
            LastNameView(path: $path)
                .environmentObject(vm)
        case .gender:
            GenderIdentityView(path: $path)
                .environmentObject(vm)
        case .photo:
            ProfilePictureView(path: $path)
                .environmentObject(vm)
        case .voice:
            VoiceCloneView(path: $path)
                .environmentObject(vm)
        case .success:
            SuccessView(path: $path)
                .environmentObject(vm)
        }
    }
}

struct PreviewScaffold<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack {
            Color("MainBackground").ignoresSafeArea()
            content()
        }
    }
}

// MARK: - Canvas Preview
#Preview {
    ContentView()                       // renders everything
}
