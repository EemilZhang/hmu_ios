import SwiftUI
import CoreLocation
import Contacts
import UserNotifications

struct PermissionsView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Environment(\.scenePhase) private var scenePhase         // ← observe app lifecycle
    @Binding var path: [Route]

    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            VStack(spacing: 32) {
            // —–– Header under back button —––
            VStack(spacing: 16) {
                Text("Help us serve you better!")
                    .fontWeight(.bold)
                    .font(.title)
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .multilineTextAlignment(.center)
                    .padding(.top, 64)
                
                Text("Please allow notification & location access to get personalized recommendations!")
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal)
                    .multilineTextAlignment(.center)
            }

            // —–– Logo —––
              Image("AngelEmoji")                 // name in Assets.xcassets
                  .resizable()               // let it resize
                  .scaledToFit()             // preserve aspect ratio
                  .frame(width: 112)         // tweak size to taste
                  .accessibilityLabel("Angel Emoji")

            PermissionButton(
                granted: vm.locationGranted,
                label: "Enable Location",
                emoji: "🗺",
                action: vm.requestLocation
            )

            PermissionButton(
                granted: vm.contactsGranted,
                label: "Enable Contacts",
                emoji: "📲",
                action: vm.requestContacts
            )

            PermissionButton(
                granted: vm.notificationsGranted,
                label: "Enable Notifications",
                emoji: "🔔",
                action: vm.requestNotifications
            )

            Spacer()

            VStack(spacing: 16) {
                Text("HMU will never save or store location data.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 24)
                
                let isEnabled = vm.locationGranted && vm.contactsGranted && vm.notificationsGranted

                Button {
                    // Ensure fresh phone auth flow; avoid stale verification state
                    vm.verificationID = nil
                    path.append(.phone)
                } label: {
                    Text("Continue")
                        .fontWeight(.bold)
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .background(Color("MainAccent"))
                .foregroundColor(.white)
                .cornerRadius(100)
                .padding(.horizontal)
                .opacity(isEnabled ? 1 : 0.6)
                .disabled(!isEnabled)

            }
 


            }
        }
        .padding(.horizontal)
        .navigationBarBackButtonHidden(true)
        
        // ––––– ALERT –––––
        .alert(item: $vm.activeAlert) { alert in
            Alert(
                title: Text("Permission Required"),
                message: Text(alert.message),
                primaryButton: .default(Text("Open Settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                },
                secondaryButton: .cancel()
            )
        }
        // ––––– REFRESH WHEN APP RETURNS FROM SETTINGS –––––
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }

            // move the state mutation out of the current view-update cycle
            DispatchQueue.main.async {
                vm.refreshPermissions()
            }
        }
    }
}

// MARK: – Pill-style permission button
private struct PermissionButton: View {
    let granted: Bool
    let label: String
    let emoji: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(granted ? "✅" : emoji)
                    .font(.system(size: 24))      // adjust size to taste
                    .frame(width: 28)             // align with text
                    .foregroundColor(granted ? .green : .primary)

                Text(granted ? "\(label.replacingOccurrences(of: "Enable ", with: "")) Enabled"
                             : label)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.white)
            .clipShape(Capsule())               // full-pill shape
            .shadow(color: .black.opacity(0.05),
                    radius: 3, y: 2)            // subtle lift
        }
        .disabled(granted)                      // no tap if already granted
    }
}

// MARK: – Preview
#Preview {
    PreviewScaffold {
        PermissionsView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
