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
        VStack(spacing: 32) {
            Text("Create your voice clone")
                .font(.title).bold()
                .multilineTextAlignment(.center)

            Text("Tap the mic and read anything for at least 15 seconds (1 minute is ideal).")
                .multilineTextAlignment(.center)

            // ── Mic button & timer ────────────────────────────────────────────
            Button {
                do { try vm.toggleRecording() }
                catch { localError = error.localizedDescription }   // surface errors
            } label: {
                Image(systemName: vm.isRecording
                      ? "stop.circle.fill"
                      : "mic.circle.fill")
                    .resizable()
                    .frame(width: 120, height: 120)
            }
            .foregroundColor(.white)
            .accessibilityLabel(vm.isRecording ? "Stop recording" : "Start recording")

            Text(timeString(from: vm.recordingSeconds))
                .font(.system(.title, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))

            Spacer()

            // ── Continue / Upload ─────────────────────────────────────────────
            if isUploading {
                ProgressView()
            } else {
                Button("Next") {
                    Task {
                        isUploading = true
                        defer { isUploading = false }          // always reset
                        do {
                            try await vm.uploadVoice()
                            try? await vm.writeToFirestore()
                            path.append(.success)
                        } catch {
                            localError = error.localizedDescription
                        }
                    }
                }
                .disabled(vm.isRecording || vm.recordingSeconds < 15)
                .fontWeight(.bold)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.white.opacity(0.2))
                .foregroundColor(.white)
                .cornerRadius(12)
                .padding(.horizontal)
            }
        }
        .padding()
        // ── permission / error alerts ─────────────────────────────────────────
        .alert(item: $vm.activeAlert, content: alert(for:))      // permission alerts
        .alert("Error", isPresented: .constant(localError != nil)) {
            Button("OK") { localError = nil }
        } message: {
            Text(localError ?? "")
        }
        .navigationBarBackButtonHidden(true)
    }

    // MARK: – Helpers
    private func timeString(from sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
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
