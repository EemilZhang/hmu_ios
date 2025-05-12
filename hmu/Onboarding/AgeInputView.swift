//
//  AgeInputView.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//


import SwiftUI

struct AgeInputView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    @State private var age = 17

    var body: some View {
        VStack {
            Spacer()

            // Main prompt
            Text("What's your age?")
                .font(.title)
                .foregroundStyle(.white)
                .bold()
                .padding(.top, 40)

            Spacer()

            // Wheel picker near the bottom, on a soft gray/white backdrop
            Picker("Age", selection: $age) {
                ForEach(13...100, id: \.self) { Text("\($0)") }
            }
            .pickerStyle(.wheel)
            .frame(maxHeight: 150)
            .background(Color(.systemGray6))           // subtle white-gray
            .cornerRadius(16)
            .padding(.horizontal)

            // Full-width “Next” button
            Button {
                vm.age = age
                path.append(.permissions)
            } label: {
                Text("Next")
                    .fontWeight(.bold)
                    .frame(maxWidth: .infinity)        // full width
                    .padding()
            }
            .background(Color.white.opacity(0.2))       // light, translucent white
            .foregroundColor(.white)
            .cornerRadius(12)
            .padding(.horizontal)
            .padding(.top)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left").fontWeight(.bold)
                }
                .foregroundColor(.white)
            }
            ToolbarItem(placement: .principal) {
                Text("What age are you?")
                    .font(.headline).bold().foregroundColor(.white)
            }
        }

    }
}

// MARK: - Preview
#Preview {
    PreviewScaffold {
        AgeInputView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
