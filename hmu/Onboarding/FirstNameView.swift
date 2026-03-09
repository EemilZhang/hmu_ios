//
//  FirstNameView.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//  Updated 11/05/2025.
//

import SwiftUI

struct FirstNameView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    @FocusState private var firstNameIsFocused: Bool

    private let pillBG  = Color.white
    
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            
            VStack(spacing:32) {

                
                /* ---------- Prompt ---------- */
                Text("Tell us your first name")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.top, 64)
                    .padding(.bottom, 20)
                
                ZStack() {
                    if vm.firstName.isEmpty {
                        Text("First Name")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(Color.white.opacity(0.45))
                    }
                    
                    TextField("                       ", text: $vm.firstName)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.words)
                        .disableAutocorrection(true)
                        .focused($firstNameIsFocused)
                        .tint(.white)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .onAppear {
                    // Small delay helps ensure focus after navigation animation
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        firstNameIsFocused = true
                    }
                }
                
                Spacer()
                
                /* ---------- Next button ---------- */
                Button {
                    path.append(.lname)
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
                .disabled(vm.firstName.isEmpty)
                .opacity(vm.firstName.isEmpty ? 0.6 : 1)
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
        FirstNameView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
