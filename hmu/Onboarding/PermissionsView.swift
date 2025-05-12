import SwiftUI
import CoreLocation
import Contacts

struct PermissionsView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Environment(\.scenePhase) private var scenePhase         // ← observe app lifecycle
    @Binding var path: [Route]

    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            // —–– Logo —––
                      Image("Logo")                 // name in Assets.xcassets
                          .resizable()               // let it resize
                          .scaledToFit()             // preserve aspect ratio
                          .frame(width: 189)         // tweak size to taste
                          .accessibilityLabel("HMU logo")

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

            Spacer()

            Button {
                path.append(.grade)
            } label: {
                Text("Next")
                    .fontWeight(.bold)
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .background(Color.white.opacity(0.2))
            .foregroundColor(.white)
            .cornerRadius(12)
            .padding(.horizontal)
            .disabled(!(vm.locationGranted && vm.contactsGranted))

            Text("HMU will never save or store location data. HMU only uses your approximate location.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundColor(.white.opacity(0.9))
                .padding(.bottom, 16)
                .padding(.horizontal, 24)
        }
        .padding(.top, 20)
        .padding(.horizontal)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left").fontWeight(.bold)
                }
                .foregroundColor(.white)
            }
            ToolbarItem(placement: .principal) {
                Text("Please allow access")
                    .font(.headline).bold().foregroundColor(.white)
            }
        }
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
        .onChange(of: scenePhase) { phase in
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
