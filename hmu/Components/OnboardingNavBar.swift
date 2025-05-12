import SwiftUI                // ← don’t forget this!

// MARK: – View-modifier that draws the blue header
struct OnboardingNavBar: ViewModifier {
    let title: String
    @Binding var path: [Route]
    var trailing: (() -> Void)? = nil        // optional ℹ️ button
    
    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // ── ← chevron ─────────────────────────────────────────────
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        if !path.isEmpty { path.removeLast() }
                    } label: {
                        Image(systemName: "chevron.left")
                            .fontWeight(.bold)
                    }
                }
                
                // ── centred headline ────────────────────────────────────
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline).bold()
                }
                
                // ── optional trailing button ─────────────────────────────
                if let action = trailing {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: action) {
                            Image(systemName: "info.circle")
                                .imageScale(.large)
                        }
                    }
                }
            }
    }
}

// MARK: – Convenience wrapper so the call site is short
extension View {
    /// Usage: `.onboardingNavBar("Screen title", path: $path)`
    func onboardingNavBar(
        _ title: String,
        path: Binding<[Route]>,
        trailing: (() -> Void)? = nil
    ) -> some View {
        modifier(OnboardingNavBar(title: title, path: path, trailing: trailing))
    }
}
