import SwiftUI

struct LandingView: View {
    @Binding var path: [Route]

    var body: some View {
        Button(action: { path.append(.welcome) }) {
            ZStack {
                VStack {
                Spacer()
              Image("Logo")
                  .resizable()
                  .scaledToFit()
                  .frame(width: 300)
                  .accessibilityLabel("HMU logo")
                Spacer()
                Text("Get started")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundColor(.white)
                    .padding(.horizontal)
                    .fontWeight(.bold)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(PlainButtonStyle())
        .navigationBarHidden(true)
    }
}

#Preview {
    LandingView(path: .constant([]))
        .environmentObject(RegistrationViewModel())
}
