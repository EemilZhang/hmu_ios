import SwiftUI

struct GenderIdentityView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    // MARK: – Helpers to map your existing enum to titles, assets & colors
    private func title(for g: Gender) -> String {
        switch g {
        case .male:     return "Boy"
        case .female:   return "Girl"
        case .nonBinary:return g.rawValue  // "Non-binary"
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

            VStack(spacing: 32) {
                Spacer()

                Text("What do you identify as ?")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(Color.white)

                HStack(spacing: 24) {
                    ForEach(Gender.allCases.prefix(2)) { g in
                        card(for: g)
                    }
                }

                card(for: .nonBinary)

                Spacer()
            }
            .padding(.horizontal, 24)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left").fontWeight(.bold)
                }
                .foregroundColor(.white)
            }
        }
    }

    @ViewBuilder
    private func card(for g: Gender) -> some View {
        Button {
            vm.gender = g
            path.append(.photo)
        } label: {
            VStack(spacing: 8) {
                Image(assetName(for: g))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                Text(title(for: g))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(Color.white)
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
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(bgColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white, lineWidth: isSelected ? 4 : 2)
            )
            .shadow(
                color: .black.opacity(isSelected ? 0.3 : 0.15),
                radius: isSelected ? 10 : 5,
                x: 0, y: 4
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(
                .spring(response: 0.3, dampingFraction: 0.6),
                value: configuration.isPressed
            )
    }
}


#Preview {
    NavigationStack {
        GenderIdentityView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
