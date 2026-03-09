//
//  VoiceCloneView.swift
//  hmu
//
//  Created by Eemil Zhang on 08/05/2025.
//  Updated 09/05/2025 – robust microphone-permission flow & better error UI
//

import SwiftUI
import AVKit                                // -- Only needed for preview-player demo

struct VoiceCloneView: View {
    // ── Environment / State ───────────────────────────────────────────────────
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    @State private var isUploading = false
    @State private var localError: String?          // Local upload / record errors

    // If you embed a short demo-player, keep a ref here
    @State private var demoURL: URL?

    // ── View ──────────────────────────────────────────────────────────────────
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }

            // Step badge top-right to match design
            //StepBadge(current: 2, total: 3)
            //   .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            //    .padding(.trailing, 20)
            //    .padding(.top, 10)

            VStack(spacing: 28) {
                // Title
                Text("Train your saymoji")
                    .font(.system(size: 36, weight: .heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.top, 64)

                // Prompt card with layered shape
                PromptCard(
                    emoji: "😂",
                    prompt: "The last time I laughed so hard I cried was when…"
                )
                .padding(.horizontal, 20)

                // Helper copy
                VStack(spacing: 8) {
                    
                    //Text("Swipe left to skip. Record to answer.")
                    //    .font(.footnote)
                    //    .foregroundStyle(.white.opacity(0.9))

                    if vm.isRecording {
                        HStack(spacing: 8) {
                            Text("Recording • \(timeString(from: vm.recordingSeconds))")
                                .font(.subheadline.monospaced())
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        .transition(.opacity)
                    } else {
                        HStack(spacing: 6) {
                            //Text("Start speaking to reply")
                            //    .foregroundStyle(.white)
                            //    .font(.subheadline)
                            //Image(systemName: "ear.and.waveform")
                            //   .foregroundColor(.white.opacity(0.9))
                        }
                        Text("Talk for at least 30 sec")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .padding(.top, 6)

                Spacer(minLength: 0)

                // Microphone button
                MicRecordButton(isRecording: vm.isRecording) {
                    do { try vm.toggleRecording() }
                    catch { localError = error.localizedDescription }
                }
                .accessibilityLabel(vm.isRecording ? "Stop recording" : "Start recording")
                .disabled(isUploading)

                // iOS home indicator spacing
                Color.clear.frame(height: 6)
            }

            // Upload Spinner overlay
            if isUploading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.15))
            }
        }
        .padding(.horizontal)
        // ── permission / error alerts ─────────────────────────────────────────
        .alert(item: $vm.activeAlert, content: alert(for:))      // permission alerts
        .alert("Error", isPresented: .constant(localError != nil)) {
            Button("OK") { localError = nil }
        } message: {
            Text(localError ?? "")
        }
        .navigationBarBackButtonHidden(true)
        .onChange(of: vm.isRecording) { _, newValue in
                    if !newValue { // && vm.recordingSeconds >= 15
                        Task {
                            isUploading = true
                            defer { isUploading = false }
                            do {
                                try await vm.uploadVoice()
                                try? await vm.writeToFirestore()
                                // After successful upload and save, continue onboarding
                                if vm.firstName.isEmpty {
                                    path.append(.fname)
                                } else {
                                    path.removeAll() // go to HomeView
                                }
                            } catch {
                                localError = error.localizedDescription
                            }
                        }
                    }
                }
    }

    // MARK: – Helpers
    private func timeString(from sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }

    // MARK: – Subviews
    private struct StepBadge: View {
        let current: Int
        let total: Int
        var body: some View {
            Text("\(current)/\(total)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 1.2)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                )
        }
    }

    private struct PromptCard: View {
        let emoji: String
        let prompt: String
        private let corner: CGFloat = 36

        var body: some View {
            ZStack {
                // Tilted back plate
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color.white.opacity(0.28))
                    .offset(x: 18, y: 14)
                    .rotationEffect(.degrees(-6))

                // Main card
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.08), radius: 20, x: 0, y: 12)
                    .overlay(
                        VStack(spacing: 20) {
                            ZStack {
                                Circle()
                                    .fill(Color.pink.opacity(0.18))
                                    .frame(width: 96, height: 96)
                                Text(emoji)
                                    .font(.system(size: 56))
                            }
                            Text(prompt)
                                .font(.system(size: 24, weight: .semibold, design: .rounded))
                                .foregroundColor(.black)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .lineLimit(3)
                                .padding(.horizontal, 8)
                        }
                        .padding(28)
                    )
            }
            .frame(height: 360)
        }
    }

    private struct MicRecordButton: View {
        let isRecording: Bool
        let action: () -> Void

        @State private var pulse: Bool = false

        var body: some View {
            Button(action: {
                action()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }) {
                ZStack {
                    if isRecording {
                        Circle()
                            .stroke(Color.pink.opacity(0.35), lineWidth: 14)
                            .scaleEffect(pulse ? 1.25 : 1.0)
                            .opacity(pulse ? 0.2 : 0.45)
                            .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)
                    }
                    Circle()
                        .fill(Color("MainAccent"))
                        .frame(width: 86, height: 86)
                        .overlay(
                            Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.white)
                        )
                }
            }
            .onAppear { pulse = isRecording }
            .onChange(of: isRecording) { _, newValue in pulse = newValue }
        }
    }

    // Custom alert builder so we can show "Settings" for microphoneDenied
    private func alert(for perm: RegistrationViewModel.PermissionAlert) -> Alert {
        switch perm {
        case .microphoneDenied:
            return Alert(
                title: Text("Microphone Permission"),
                message: Text(perm.message),
                primaryButton: .default(Text("Settings")) {
                    vm.openSettings()
                },
                secondaryButton: .cancel(Text("Not Now"))
            )
        default:
            return Alert(
                title: Text("Permission Required"),
                message: Text(perm.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

// MARK: – Canvas Preview
#Preview {
    PreviewScaffold {
        VoiceCloneView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
