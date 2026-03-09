/*
 PhoneAuthView.swift
 hmu

 Re‑styled to match the blue onboarding mock‑ups shared on 10 May 2025
 NOTE 11 May 2025: Always prepends the selected dial code (+XX) before
 saving/sending the phone number so that it is stored in full E.164 format.
 */

import SwiftUI
import FirebaseAuth

// MARK: ‑ View‑model helpers -------------------------------------------------

fileprivate enum AuthPhase {          // which step of the flow we are in
    case enterPhone
    case enterCode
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
    var isLogin: Bool = false

    // UI State
    @State private var countryCode = "+1 🇺🇸"   // ↖︎ add this at the top of the view
    @State private var localPhoneNumber = ""

    @State private var phase: AuthPhase = .enterPhone
    @State private var code = ""
    @State private var errorMsg: String?
    @State private var isLoading = false

    // countdown timer
    @State private var remaining = 30
    @State private var timer: Timer?

    // focus management
    @FocusState private var phoneFocused: Bool
    // keyboard spacing
    @State private var isKeyboardShown: Bool = false

    // MARK: UI
    var body: some View {
        ZStack {

            OnboardingBackButton {
                if phase == .enterCode {
                    withAnimation(.easeOut) {
                        phase = .enterPhone
                        code = ""
                        timer?.invalidate(); timer = nil
                    }
                } else {
                    if !path.isEmpty { path.removeLast() }
                }
            }

            VStack(spacing: 32) {
                Group {
                    if phase == .enterPhone {
                        Text("What's your mobile number?")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.top, 64)
                        
                    } else {
                        VStack(spacing: 8) {
                            Text("Enter the 6-digit code")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .padding(.top, 64)
                            Text("We've sent to \(vm.phoneNumber)")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.85))
                                .multilineTextAlignment(.center)
                        }
                    }
                }

                // -- INPUT FIELDS -------------------------------------------
                VStack(spacing: 28) {
                    if phase == .enterPhone {
                        // Phone number textfield
                        HStack {
                            // Country code picker – simple for now
                            Menu {
                                ForEach(["+1 🇺🇸", "+1 🇨🇦", "+44 🇬🇧", "+358 🇫🇮"], id: \.self) { code in
                                    Button(code) { countryCode = code }
                                }
                            } label: {
                                Text(countryCode)
                                    .font(.title)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                            }
                            .padding(.leading, 4)

                            ZStack(alignment: .leading) {
                                if localPhoneNumber.isEmpty {
                                    Text("000 0000 000")
                                        .font(.title)
                                        .foregroundColor(.white.opacity(0.25))
                                        .fontWeight(.medium)
                                        .padding(.vertical, 14)
                                        .padding(.horizontal, 4)
                                }
                                
                                TextField("", text: $localPhoneNumber)
                                    .font(.title)
                                    .fontWeight(.medium)
                                    .keyboardType(.phonePad)
                                    .foregroundColor(.white)
                                    .focused($phoneFocused)
                                    .submitLabel(.next)
                                    .padding(.vertical, 14)
                                    .padding(.horizontal, 4)
                            }
                        }
                        
                    } else {
                        OTPField(text: $code)
                            .padding(.top, 8)
                            .onChange(of: code) { _, newValue in
                                // auto‑submit when the 6‑digit code is collected
                                if newValue.count == 6 { Task { await verify() } }
                            }
                        // centered countdown under the code boxes
                        Text("0:\(String(format: "%02d", remaining))")
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .opacity(phase == .enterCode ? 1 : 0)
                    }
                }

                

                Spacer()
                
                VStack(spacing: 8) {
                    // Sub‑caption
                    if phase == .enterPhone {
                        Text("We'll send you an SMS verification code.")
                            .font(.footnote)
                            .foregroundColor(.white.opacity(0.8))
                    } else {
                        Text("")
                            .foregroundColor(.clear)
                    }
                    // -- PRIMARY BUTTON / SPINNER (code screen replaces button) --
                    if phase == .enterCode && isLoading {
                        ZStack {
                            RoundedRectangle(cornerRadius: 100, style: .continuous)
                                .fill(Color("MainAccent"))
                                .frame(height: 56)
                            ProgressView()
                                .tint(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal)
                    } else {
                        Button(action: primaryAction) {
                            Group {
                                if phase == .enterPhone && isLoading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text(phase == .enterPhone ? "Next" : "Verify")
                                        .fontWeight(.bold)
                                        .font(.title2)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                        }
                        .background(Color("MainAccent"))
                        .foregroundColor(.white)
                        .cornerRadius(100)
                        .padding(.horizontal)
                        .opacity((disablePrimary || isLoading) ? 0.5 : 1)
                        .disabled(disablePrimary || isLoading)
                    }

                    // -- RESEND (code screen) --------------------------------
                    if phase == .enterCode {
                        VStack(spacing: 8) {
                            Text("Didn't get the code?")
                                .font(.footnote)
                                .foregroundColor(.white.opacity(0.75))
                                .multilineTextAlignment(.center)
                            Button(action: { Task { await sendCode() } }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                    Text("Resend Code")
                                        .fontWeight(.semibold)
                                }
                            }
                            .font(.subheadline)
                            .disabled(remaining > 0)
                            .opacity(remaining > 0 ? 0.5 : 1)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(.bottom, isKeyboardShown ? 24 : 0)

                // -- ERROR & LOADING ----------------------------------------
                if let errorMsg {
                    Text(errorMsg)
                        .font(.footnote)
                        .foregroundColor(Color.red.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.top, -12)
                }

                

            }
        }
        .padding(.horizontal, 24)
        .onAppear { 
            phoneFocused = true
            parseExistingPhoneNumber()
            // Only auto-enter code when explicitly in login flow
            if isLogin, vm.verificationID != nil { phase = .enterCode }
        }
        .onChange(of: vm.verificationID) { _, newValue in
            if isLogin, newValue != nil {
                withAnimation(.easeOut) { phase = .enterCode; if timer == nil { startTimer() } }
            }
        }
        .onDisappear { timer?.invalidate(); timer = nil }
        // Observe keyboard for padding behavior
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardShown = false
        }
        .navigationBarBackButtonHidden(true)

    }

    // MARK: actions ----------------------------------------------------------

    private var disablePrimary: Bool {
        if phase == .enterPhone {
            // Use local input while user is typing; VM phone is only set after sendCode
            return localPhoneNumber.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression).count < 7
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

        // ✅ Build E.164 from local digits and selected dial code, without
        //    mutating the VM until we successfully initiate verification.
        let digitsOnly = localPhoneNumber.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
        let dial = String(countryCode.split(separator: " ").first ?? "")  // extracts "+1" from "+1 🇺🇸"
        let e164 = dial + digitsOnly

        do {
            try await vm.sendCode(to: e164)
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
            if isLogin {
                await vm.loadExistingProfile()
                if vm.firstName.isEmpty {
                    path.append(.fname)
                } else {
                    path.removeAll() // HomeView becomes root when profile exists
                }
            } else {
                // Sign-up flow: if this phone already has a profile, jump to Home
                await vm.loadExistingProfile()
                if !vm.firstName.isEmpty {
                    path.removeAll()  // go to HomeView (root)
                } else {
                    path.append(.grade)
                }
            }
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
    
    // MARK: - Helper methods -------------------------------------------------
    
    /// Parse existing phone number to extract country code and update UI accordingly
    private func parseExistingPhoneNumber() {
        guard !vm.phoneNumber.isEmpty else { return }
        
        // Check if the phone number already has a country code prefix
        let phoneNumber = vm.phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Define known country codes and their corresponding UI strings
        let countryCodeMap: [String: String] = [
            "+1": "+1 🇺🇸",
            "+44": "+44 🇬🇧", 
            "+358": "+358 🇫🇮"
        ]
        
        // Find the matching country code
        for (code, uiString) in countryCodeMap {
            if phoneNumber.hasPrefix(code) {
                countryCode = uiString
                // Remove the country code from the phone number for display (into local input)
                let digitsOnly = phoneNumber.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
                let codeDigits = code.replacingOccurrences(of: "+", with: "")
                if digitsOnly.hasPrefix(codeDigits) {
                    localPhoneNumber = String(digitsOnly.dropFirst(codeDigits.count))
                } else {
                    localPhoneNumber = digitsOnly
                }
                break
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
