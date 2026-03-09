import SwiftUI
import Foundation
import FirebaseAuth

struct ChatView: View {
    @StateObject var vm: ChatViewModel
    @FocusState private var isInputFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var dragStartLocation: CGPoint? = nil
    @State private var suppressBackGesture: Bool = false

    init(targetUser: DirectoryUser) {
        _vm = StateObject(wrappedValue: ChatViewModel(targetUser: targetUser))
    }

    var body: some View {
        ZStack(alignment: .top) {
            // White card background leaving a thin blue border like HomeView
            Color.white
                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
                .padding(.top, 24)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                // Header
                HStack(spacing: 12) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)
                    }
                    avatar
                    Text(vm.targetUser.displayName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.black)
                    Spacer()
                    Image(systemName: "bubble.right.fill")
                        .foregroundStyle(.black.opacity(0.7))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                ScrollViewReader { proxy in
                    if vm.messages.isEmpty {
                        VStack(spacing: 12) {
                            Image("NewChat")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80)
                            Text("Start the talk with \(vm.targetUser.displayName)’s clone")
                                .font(.system(size: 18, weight: .semibold))
                            Text("Record or type your message")
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture { isInputFocused = false }
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                ForEach(vm.messages) { msg in
                                    bubble(for: msg)
                                        .id(msg.id)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 20)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { isInputFocused = false }
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                if let last = vm.messages.last {
                                    proxy.scrollTo(last.id, anchor: .bottom)
                                }
                            }
                        }
                        .onChange(of: vm.messages) {
                            if let last = vm.messages.last {
                                DispatchQueue.main.async {
                                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                                }
                            }
                        }
                        .onChange(of: vm.messages.count) {
                            DispatchQueue.main.async {
                                if let last = vm.messages.last {
                                    withAnimation(.easeOut) { proxy.scrollTo(last.id, anchor: .bottom) }
                                }
                            }
                        }
                    }
                }

                if vm.sending {
                    HStack {
                        Spacer()
                        ProgressView()
                            .progressViewStyle(.circular)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                } else {
                    inputBar
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                }
            }
            .padding(.top, 64)
        }
        .navigationBarTitleDisplayMode(.inline)
        .background(Color("MainBackground").ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            vm.startListening()
            // Mark this clone chat as currently open to suppress notifications
            let uid = Auth.auth().currentUser?.uid
            let deterministicId = uid.map { "\($0):ai:\(vm.targetUser.id)" }
            ChatSessionTracker.shared.setOpenChat(cloneOwnerId: vm.targetUser.id, conversationId: deterministicId)
        }
        .onDisappear {
            // Clear open chat marker when leaving
            ChatSessionTracker.shared.setOpenChat(cloneOwnerId: nil)
        }
        .onChange(of: vm.sending) { _, sending in
            if sending { isInputFocused = false }
        }
        // Full-screen drag-to-go-back (Telegram-like)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 15, coordinateSpace: .local)
                .onChanged { value in
                    if dragStartLocation == nil { dragStartLocation = value.startLocation }
                }
                .onEnded { value in
                    guard !suppressBackGesture else { dragStartLocation = nil; return }
                    let horizontal = value.translation.width
                    let vertical = abs(value.translation.height)
                    if horizontal > 80 && horizontal > vertical {
                        dismiss()
                    }
                    dragStartLocation = nil
                }
        )
    }

    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let url = vm.targetUser.avatarURL {
                    CachedAsyncImage(
                        url: url,
                        content: { image in
                            image
                                .resizable()
                                .scaledToFill()
                        },
                        placeholder: {
                            ZStack {
                                Circle().fill(Color(.systemGray5))
                                ProgressView().progressViewStyle(.circular)
                            }
                        }
                    )
                } else {
                    ZStack {
                        Circle().fill(Color(.systemGray5))
                        Image(systemName: "person.crop.circle")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                            .foregroundColor(.gray)
                    }
                }
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())

            if vm.targetUser.isOnline {
                Circle().fill(Color.green).frame(width: 10, height: 10)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .offset(x: 4, y: 4)
            }
        }
    }

    @ViewBuilder
    private func bubble(for msg: ChatMessage) -> some View {
        let isMine = msg.senderId == (try? AuthProvider.currentUID())
        let isAssistant = msg.role == "assistant"
        HStack(alignment: .bottom, spacing: 8) {
            if isMine { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
                if !isAssistant {
                    Text(msg.content.removingBracketedTags())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(isMine ? Color("MainAccent") : Color("MainBackground"))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                if isAssistant {
                    // Audio status row: spinner while processing/downloading; play/pause when ready
                    HStack(spacing: 10) {
                        if vm.isAudioProcessing(for: msg) || vm.isAudioFetching(for: msg) {
                            ProgressView().progressViewStyle(.circular)
                                .scaleEffect(0.8)
                        } else if vm.hasPlayableAudio(for: msg) {
                            Button(action: { vm.togglePlay(for: msg) }) {
                                Image(systemName: vm.isPlaying(message: msg) ? "pause.fill" : "play.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Color("MainAccent"))
                                    .clipShape(Capsule())
                            }

                            if let url = vm.audioLocalURLs[msg.id] {
                                WaveformScrubber(
                                    url: url,
                                    progress: vm.playbackProgress(for: msg),
                                    onScrub: { vm.seek(to: $0, for: msg) },
                                    currentTimeText: vm.formattedTime(vm.currentTime(for: msg)),
                                    durationText: vm.formattedTime(vm.duration(for: msg)),
                                    onScrubBegan: { suppressBackGesture = true },
                                    onScrubEnded: { suppressBackGesture = false },
                                    accentColor: Color("MainAccent"),
                                    waveformColor: Color("MainAccent"),
                                    progressOverlayColor: Color("MainAccent").opacity(0.25)
                                )
                                .frame(height: 52)
                            } else {
                                MiniWaveformView(progress: vm.playbackProgress(for: msg), level: vm.isPlaying(message: msg) ? vm.currentLevel(for: msg) : 0)
                                    .frame(height: 24)
                                    .animation(.linear(duration: 0.05), value: vm.currentLevel(for: msg))
                            }
                        }
                    }
                    .padding(.leading, 6)
                }
            }
            if !isMine { Spacer(minLength: 40) }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 12) {
            TextField("Message", text: $vm.inputText)
                .padding(12)
                .background(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color(.systemGray5), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .focused($isInputFocused)
                .disabled(vm.sending)

            Button(action: { isInputFocused = false; Task { await vm.send() } }) {
                ZStack {
                    Circle().fill(Color(.systemGray6)).frame(width: 40, height: 40)
                    if vm.sending {
                        ProgressView().progressViewStyle(.circular)
                    } else {
                        Image("SentIcon")
                            .resizable()
                            .frame(width: 18, height: 18)
                    }
                }
            }
            .disabled(vm.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.sending)
        }
    }
}

// Tiny helper to avoid polluting models
enum AuthProvider {
    static func currentUID() throws -> String {
        if let uid = FirebaseAuth.Auth.auth().currentUser?.uid { return uid }
        throw NSError(domain: "Auth", code: 0, userInfo: [NSLocalizedDescriptionKey: "Not signed in"])
    }
}

// MARK: - Mini waveform + progress view
struct MiniWaveformView: View {
    var progress: Double      // 0..1
    var level: CGFloat        // 0..1
    var trackColor: Color = Color.gray.opacity(0.35)
    var progressColor: Color = Color("MainAccent")
    private let barCount = 12
    private let barSpacing: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let availableWidth = geo.size.width
            let barWidth = (availableWidth - CGFloat(barCount - 1) * barSpacing) / CGFloat(barCount)

            ZStack(alignment: .leading) {
                // Background bars (track)
                waveformStack(height: geo.size.height, barWidth: barWidth, color: trackColor)

                // Foreground bars (progress fill)
                waveformStack(height: geo.size.height, barWidth: barWidth, color: progressColor)
                    .mask(
                        Rectangle()
                            .frame(width: max(0, min(1, progress)) * availableWidth)
                            .alignmentGuide(.leading) { d in d[.leading] }
                    )
            }
        }
        .frame(minWidth: 120)
    }

    @ViewBuilder
    private func waveformStack(height: CGFloat, barWidth: CGFloat, color: Color) -> some View {
        HStack(spacing: barSpacing) {
            ForEach(0..<barCount, id: \.self) { i in
                let normalized = barHeightFactor(index: i)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(color)
                    .frame(width: barWidth, height: max(3, height * normalized))
                    .animation(.linear(duration: 0.05), value: level)
            }
        }
    }

    private func barHeightFactor(index: Int) -> CGFloat {
        let x = Double(index) / Double(max(1, barCount - 1))
        // Base shape across bars (0.2..1.0)
        let base = 0.2 + 0.8 * sin(Double.pi * x)
        // Dynamic scale from audio level (0.4..1.0)
        let dynamic = 0.4 + 0.6 * Double(max(0, min(1, level)))
        return CGFloat(base * dynamic)
    }
}



// MARK: - String sanitization
extension String {
    /// Removes anything enclosed in square brackets (e.g., "[smile]" or "[angry]")
    /// and collapses extra whitespace.
    func removingBracketedTags() -> String {
        let pattern = "\\[[^\\]]*\\]"
        do {
            let regex = try NSRegularExpression(pattern: pattern, options: [])
            let range = NSRange(location: 0, length: (self as NSString).length)
            let stripped = regex.stringByReplacingMatches(in: self, options: [], range: range, withTemplate: "")
            // Collapse multiple whitespace/newlines to a single space and trim
            let collapsed = stripped.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return self
        }
    }
}

