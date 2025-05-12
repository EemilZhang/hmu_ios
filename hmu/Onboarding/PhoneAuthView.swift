/*
 PhoneAuthView.swift
 hmu

 Re‑styled to match the blue onboarding mock‑ups shared on 10 May 2025
 NOTE 11 May 2025: Always prepends the selected dial code (+XX) before
 saving/sending the phone number so that it is stored in full E.164 format.
 */

import SwiftUI
import FirebaseAuth

// MARK: ‑ View‑model helpers -------------------------------------------------

fileprivate enum AuthPhase {          // which step of the flow we are in
    case enterPhone
    case enterCode
}

/// A pill‑shaped primary button that matches the mocks
fileprivate struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(configuration.isPressed ? 0.25 : 0.3))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.12), radius: 8, x: 0, y: 4)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Six separate boxes for the verification code – feels more native than one TF
fileprivate struct OTPField: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            HStack(spacing: 12) {
                ForEach(0..<6) { idx in
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white.opacity(0.18))
                            .frame(height: 52)
                        // character or blinking cursor
                        Text(character(at: idx))
                            .font(.system(size: 22, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                }
            }
            // A hidden textfield that actually receives the input
            TextField("", text: $text)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .foregroundColor(.clear)
                .accentColor(.clear)
                .frame(width: 0, height: 0)
                .opacity(0.05)
                .focused($isFocused)
        }
        .onTapGesture { isFocused = true }
    }

    private func character(at index: Int) -> String {
        if index < text.count {
            return String(text[text.index(text.startIndex, offsetBy: index)])
        } else if index == text.count && isFocused { // blinking cursor
            return "|"
        }
        return ""
    }
}

// MARK: ‑ Main View ----------------------------------------------------------

struct PhoneAuthView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    // UI State
    @State private var countryCode = "+1 🇺🇸"   // ↖︎ add this at the top of the view

    @State private var phase: AuthPhase = .enterPhone
    @State private var code = ""
    @State private var errorMsg: String?
    @State private var isLoading = false

    // countdown timer
    @State private var remaining = 30
    @State private var timer: Timer?

    // focus management
    @FocusState private var phoneFocused: Bool

    // MARK: UI
    var body: some View {
        ZStack {

            VStack(spacing: 32) {
                // -- TITLE ----------------------------------------------------
                Spacer()
                Group {
                    if phase == .enterPhone {
                        Text("What’s your mobile number?")
                    } else {
                        Text("We sent you a code to verify\n your number")
                            .multilineTextAlignment(.center)
                    }
                }
                .font(.title3.weight(.semibold))
                .foregroundColor(.white)
                .padding(.top, 8)

                // -- INPUT FIELDS -------------------------------------------
                VStack(spacing: 28) {
                    if phase == .enterPhone {
                        // Phone number textfield
                        HStack {
                            // Country code picker – simple for now
                            Menu {
                                ForEach(["+1 🇺🇸", "+1 🇨🇦", "+44 🇬🇧", "+358 🇫🇮"], id: \ .self) { code in
                                    Button(code) { countryCode = code }
                                }
                            } label: {
                                Text(countryCode)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                            }
                            .padding(.leading, 16)

                            TextField("Phone number", text: $vm.phoneNumber)
                                .keyboardType(.phonePad)
                                .foregroundColor(.white)
                                .focused($phoneFocused)
                                .submitLabel(.next)
                                .padding(.vertical, 14)
                                .padding(.horizontal, 4)
                        }
                        .background(Color.white.opacity(0.18))
                        .cornerRadius(12)
                        .padding(.horizontal, 32)
                    } else {
                        OTPField(text: $code)
                            .padding(.horizontal, 32)
                            .onChange(of: code) { newValue in
                                // auto‑submit when the 6‑digit code is collected
                                if newValue.count == 6 { Task { await verify() } }
                            }
                    }
                }

                // Sub‑caption
                if phase == .enterPhone {
                    Text("We’ll send you an SMS verification code.")
                        .foregroundColor(.white.opacity(0.85))
                } else {
                    Text("Sent to \(vm.phoneNumber)")
                        .foregroundColor(.white.opacity(0.85))
                }

                // -- RESEND / COUNTDOWN -------------------------------------
                if phase == .enterCode {
                    Button(action: {
                        Task { await sendCode() }
                    }) {
                        if remaining > 0 {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                Text("Retry in \(remaining) seconds")
                            }
                            .foregroundColor(.white.opacity(0.55))
                        } else {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                Text("Resend code")
                            }
                        }
                    }
                    .font(.subheadline)
                    .disabled(remaining > 0)
                }

                // -- PRIMARY BUTTON -----------------------------------------
                Button(action: primaryAction) {
                    Text(phase == .enterPhone ? "Next" : "Verify")
                        .foregroundColor(.white)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 32)
                .disabled(disablePrimary)

                // -- ERROR & LOADING ----------------------------------------
                if let errorMsg {
                    Text(errorMsg)
                        .font(.footnote)
                        .foregroundColor(Color.red.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.top, -12)
                }

                if isLoading { ProgressView().tint(.white) }

                Spacer()
            }
        }
        .onAppear { phoneFocused = true }
        .navigationBarBackButtonHidden(true)

    }

    // MARK: actions ----------------------------------------------------------

    private var disablePrimary: Bool {
        if phase == .enterPhone {
            return vm.phoneNumber.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression).count < 7
        } else {
            return code.count < 6
        }
    }

    private func primaryAction() {
        Task {
            switch phase {
            case .enterPhone:
                await sendCode()
            case .enterCode:
                await verify()
            }
        }
    }

    private func sendCode() async {
        errorMsg = nil; isLoading = true

        // ✅ Ensure the selected dial code is prepended BEFORE we attempt to send the code
        //    and before the number is persisted anywhere else in the flow.
        let digitsOnly = vm.phoneNumber.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
        let dial = String(countryCode.split(separator: " ").first ?? "")  // extracts "+1" from "+1 🇺🇸"
        vm.phoneNumber = dial + digitsOnly

        do {
            try await vm.sendCode()
            withAnimation(.easeOut) {
                phase = .enterCode
                startTimer()
            }
        } catch {
            errorMsg = error.localizedDescription
        }
        isLoading = false
    }

    private func verify() async {
        guard code.count == 6 else { return }
        errorMsg = nil; isLoading = true
        do {
            try await vm.signIn(with: code)
            timer?.invalidate()
            path.append(.fname)
        } catch {
            errorMsg = error.localizedDescription
        }
        isLoading = false
    }

    private func startTimer() {
        remaining = 30
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 {
                remaining -= 1
            } else {
                t.invalidate()
            }
        }
    }
}

// MARK: ‑ Preview ------------------------------------------------------------

#Preview {
    PreviewScaffold {
        PhoneAuthView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
