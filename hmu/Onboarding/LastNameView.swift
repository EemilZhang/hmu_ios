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
            VStack {
                Spacer()
                
                /* ---------- Prompt ---------- */
                Text("What’s your last name ?")
                    .font(.headline.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.bottom, 8)
                
                /* ---------- Large “floating” TextField ---------- */
                ZStack() {
                    if vm.lastName.isEmpty {
                        Text("Last Name")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(Color.white.opacity(0.45))
                    }
                    
                    // Empty prompt lets the placeholder above handle things
                    TextField("", text: $vm.lastName)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.words)
                        .disableAutocorrection(true)
                        .focused($lastNameIsFocused)          // ⬅️ here

                }
                .padding(.horizontal, 32)
                
                Spacer()
                
                /* ---------- Next button ---------- */
                Button {
                    path.append(.gender)
                } label: {
                    Text("Next")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .background(
                    pillBG
                        .opacity(vm.lastName.isEmpty ? 0.25 : 0.35)
                )
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, 32)
                .disabled(vm.lastName.isEmpty)
                .opacity(vm.lastName.isEmpty ? 0.6 : 1)
                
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
        LastNameView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
        
    }
}
