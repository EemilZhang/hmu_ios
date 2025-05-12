//
//  LandingView.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//


import SwiftUI

struct LandingView: View {
    @Binding var path: [Route]

    var body: some View {
        VStack {
            Spacer()
            // —–– Logo —––
                      Image("Logo")                 // name in Assets.xcassets
                          .resizable()               // let it resize
                          .scaledToFit()             // preserve aspect ratio
                          .frame(width: 300)         // tweak size to taste
                          .accessibilityLabel("HMU logo")
            Spacer()
            Button("Get started") { path.append(.age) }
                .frame(maxWidth: .infinity)
                .padding()
                .foregroundColor(.white)
                .padding(.horizontal)
                .fontWeight(.bold)
        }
        .navigationBarHidden(true)
    }
}

#Preview {
    LandingView(path: .constant([]))
        .environmentObject(RegistrationViewModel())
}
