import SwiftUI

struct GenderIdentityView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    // MARK: – Helpers to map your existing enum to titles, assets & colors
    private func title(for g: Gender) -> String {
        switch g {
        case .male:     return "Male"
        case .female:   return "Female"
        case .nonBinary:return "Non-Binary"  // "Non-binary"
        }
    }
    private func assetName(for g: Gender) -> String {
        switch g {
        case .male:     return "Boy"
        case .female:   return "Girl"
        case .nonBinary:return "Non-Binary"
        }
    }
    private func bgColor(for g: Gender) -> Color {
        switch g {
        case .male:     return Color(red: 0.68, green: 0.80, blue: 0.98)
        case .female:   return Color(red: 0.98, green: 0.67, blue: 0.72)
        case .nonBinary:return Color(red: 0.83, green: 0.68, blue: 0.95)
        }
    }

    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            VStack(spacing: 32) {

                Text("How do you identify?")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.top, 64)

                HStack(spacing: 16) {
                    ForEach(Gender.allCases) { g in
                        card(for: g)
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 24)
        }
        .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private func card(for g: Gender) -> some View {
        Button {
            vm.gender = g
            // Auto-advance immediately upon selection
            if !path.contains(.photo) {
                path.append(.photo)
            }
        } label: {
            VStack(spacing: 8) {
                Image(assetName(for: g))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                Text(title(for: g))
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
        }
        .buttonStyle(
            GenderCardStyle(
                bgColor:    bgColor(for: g),
                isSelected: vm.gender == g
            )
        )
    }
}


/// A ButtonStyle that draws the white border, shadow, and press-scale
private struct GenderCardStyle: ButtonStyle {
    let bgColor: Color
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 100)
            .padding(.vertical, 12)
            .foregroundColor(isSelected ? .black : .white)
            .background(
                isSelected ? Color.white : Color.white.opacity(0.15)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isSelected ? Color.clear : Color.clear, lineWidth: 0)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(
                .spring(response: 0.3, dampingFraction: 0.6),
                value: configuration.isPressed
            )
    }
}


#Preview {
    PreviewScaffold {
        GenderIdentityView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
