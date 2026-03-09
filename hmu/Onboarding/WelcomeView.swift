import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    var body: some View {
        ZStack {

            VStack(spacing: 24) {

            Text("Welcome to HMU!")
                              .font(.system(size: 36, weight: .heavy))
                              .foregroundStyle(.white)
                              .multilineTextAlignment(.center)
                              .padding(.horizontal, 12)

            Text("Create your digital clone and start chatting with classmates in a whole new way!")
                  .font(.system(size: 18, weight: .medium))
                  .foregroundStyle(.white.opacity(0.9))
                  .multilineTextAlignment(.center)
                  .padding(.horizontal, 32)

            // Logo area with angled white bar background
            ZStack {

                // Placeholder for logo: current emoji badge
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 112, height: 112)
                    Text("🤩")
                        .font(.system(size: 56))
                        .accessibilityLabel("Excited face emoji")
                }
            }
            .padding(.vertical, 12)

            Spacer()

            VStack(spacing: 12) {
                Button {
                    path.append(.age)
                } label: {
                    Text("Create account")
                        .fontWeight(.bold)
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .background(Color("MainAccent"))
                .foregroundColor(.white)
                .cornerRadius(100)
                .padding(.horizontal)

                Button {
                    path.append(.loginPhone)
                } label: {
                    Text("I already have an account")
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
            }


        }
        }
        .navigationBarBackButtonHidden(true)
        .padding(.top, 64)
        .padding(.bottom, 24)
    }
}

#Preview {
    PreviewScaffold {
        WelcomeView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}


