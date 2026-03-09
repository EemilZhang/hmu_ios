//
//  LastNameView.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//


import SwiftUI

struct LastNameView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    @FocusState private var lastNameIsFocused: Bool

    private let pillBG  = Color.white
    
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            VStack {
                
                /* ---------- Prompt ---------- */
                Text("What’s your last name ?")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.top, 64)
                    .padding(.bottom, 20)
                
                /* ---------- Large “floating” TextField ---------- */
                ZStack() {
                    if vm.lastName.isEmpty {
                        Text("Last Name")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(Color.white.opacity(0.45))
                    }
                    
                    // Empty prompt lets the placeholder above handle things
                    TextField("                       ", text: $vm.lastName)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.words)
                        .disableAutocorrection(true)
                        .focused($lastNameIsFocused)
                        .tint(.white)
                        .multilineTextAlignment(.center)

                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        lastNameIsFocused = true
                    }
                }
                
                Spacer()
                
                /* ---------- Next button ---------- */
                Button {
                    path.append(.gender)
                } label: {
                    Text("Next")
                        .fontWeight(.bold)
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .background(Color("MainAccent"))
                .foregroundColor(.white)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, 32)
                .disabled(vm.lastName.isEmpty)
                .opacity(vm.lastName.isEmpty ? 0.6 : 1)
                
            }
        }
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: 12)
        }

    }

}

#Preview {
    PreviewScaffold {
        LastNameView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
        
    }
}
