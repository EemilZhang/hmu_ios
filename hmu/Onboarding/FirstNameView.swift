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

    // Tweak these if you add the colours to the asset catalog
    private let bg      = Color(red: 120/255, green: 150/255, blue: 255/255)   // ≈ #78 96 FF
    private let pillBG  = Color.white
    
    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            
            VStack {

                Spacer()
                
                /* ---------- Prompt ---------- */
                Text("What’s your first name ?")
                    .font(.headline.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.bottom, 8)
                
                /* ---------- Large “floating” TextField ---------- */
                ZStack() {
                    if vm.firstName.isEmpty {
                        Text("First Name")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(Color.white.opacity(0.45))
                    }
                    
                    // Empty prompt lets the placeholder above handle things
                    TextField("", text: $vm.firstName)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.words)
                        .disableAutocorrection(true)
                        .focused($firstNameIsFocused)          // ⬅️ here

                }
                .padding(.horizontal, 32)
                
                Spacer()
                
                /* ---------- Next button ---------- */
                Button {
                    path.append(.lname)
                } label: {
                    Text("Next")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .background(
                    pillBG
                        .opacity(vm.firstName.isEmpty ? 0.25 : 0.35)
                )
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, 32)
                .disabled(vm.firstName.isEmpty)
                .opacity(vm.firstName.isEmpty ? 0.6 : 1)
                
            }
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
}

#Preview {
    PreviewScaffold {
        FirstNameView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
