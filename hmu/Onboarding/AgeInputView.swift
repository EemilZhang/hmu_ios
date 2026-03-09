import SwiftUI
import UIKit

struct AgeInputView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    @State private var selectedAge: Int = 17
    private let ages = Array(13...100)
    @State private var scrollPos: Int? = 17
    
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Text("How old are you?")
                        .font(.system(size: 36, weight: .heavy))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.top, 64)
                    
                    Text("Tell us your age so we can match you with classmates your age.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    
                    Spacer()
                    
                    
                    Image(systemName: "chevron.down")
                        .foregroundColor(.white)
                        .font(.system(size: 36, weight: .semibold))
                    
                    // Horizontal age selector centered under the arrow
                    GeometryReader { geo in
                        let itemWidth: CGFloat = 120
                        let sideMargin = max((geo.size.width - itemWidth) / 2, 0)
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 24) {
                                ForEach(ages, id: \.self) { age in
                                    Text("\(age)")
                                        .font(.system(size: age == selectedAge ? 84 : 44, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(age == selectedAge ? 1 : 0.25))
                                        .frame(width: itemWidth, height: 120)
                                        .contentShape(Rectangle())
                                        .id(age)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollPosition(id: $scrollPos)
                        .contentMargins(.horizontal, sideMargin, for: .scrollContent)
                        .scrollIndicators(.hidden)
                        .scrollTargetBehavior(.viewAligned)
                        .animation(.easeInOut(duration: 0.2), value: selectedAge)
                    }
                    .frame(height: 140)
                    Spacer()
                    Spacer()

                }
                Spacer()

                Button {
                    vm.age = selectedAge
                    path.append(.permissions)
                } label: {
                    Text("Get started")
                        .fontWeight(.bold)
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .background(Color("MainAccent"))
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, 24)
            }
        }
        .onAppear { scrollPos = selectedAge }
        .onChange(of: scrollPos) { _, newValue in
            if let v = newValue { selectedAge = v }
        }
        .navigationBarBackButtonHidden(true)
    }
}


// MARK: - Preview
#Preview {
    PreviewScaffold {
        AgeInputView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
