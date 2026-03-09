//
//  RegistrationViewModel.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//

import AVFoundation
import FirebaseFunctions
import FirebaseStorage
import Foundation
import FirebaseAuth
import FirebaseFirestore
import CoreLocation
import Contacts
import SwiftUI
import UserNotifications

@MainActor
class RegistrationViewModel: ObservableObject {
    // Collected fields
    @Published var age: Int?
    @Published var locationGranted = false
    @Published var contactsGranted = false
    @Published var notificationsGranted = false
    @Published var grade: Int?
    @Published var school = ""
    @Published var phoneNumber = ""
    @Published var verificationID: String?
    @Published var firstName = ""
    @Published var lastName  = ""
    @Published var gender: Gender?
    @Published var profileImage: UIImage?
    @Published var avatarURL: URL?

    private let functions = Functions.functions()
    
    @Published private var recorder: AVAudioRecorder?
    private var tickTimer: Timer?
    @Published var isRecording = false                   // ⬅︎ new
    @Published var recordingSeconds = 0
    @Published var voiceID: String?       // returned by Cloud
    
    private var audioPlayer: AVAudioPlayer?
    func playVoiceDemo() async {
        guard let url = demoAudioURL else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
        } catch {
            print("Voice demo playback failed → \(error)")
        }
    }

    // ── Public mic-button action ──────────────────────────────
    func toggleRecording() {
        // 1️⃣ If already recording → stop & tidy up
        if let rec = recorder, rec.isRecording {
              rec.stop()
              isRecording = false
              tickTimer?.invalidate(); tickTimer = nil
              try? AVAudioSession.sharedInstance().setActive(false)
              return           // ⬅︎  KEEP `recorder` – do NOT set it to nil here
          }

        // 2️⃣ Otherwise check / request permission first
        Task { @MainActor in
            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.playAndRecord, mode: .spokenAudio)
                try session.setActive(true, options: [.notifyOthersOnDeactivation])
            } catch {
                print("AVAudioSession error → \(error)")
                return
            }

            switch session.recordPermission {
            case .granted:
                startRecorder()
            case .denied:
                activeAlert = .microphoneDenied
            case .undetermined:
                let granted = await withCheckedContinuation { cont in
                    session.requestRecordPermission { granted in
                        cont.resume(returning: granted)
                    }
                }
                granted ? startRecorder()
                        : (activeAlert = .microphoneDenied)
            @unknown default:
                break
            }
        }
    }

    // MARK: – Private helpers
    private func startRecorder() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".m4a")   // unique file every time

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1
        ]

        do {
            recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder?.record()
            isRecording      = true
            recordingSeconds = 0

            // fresh timer
            tickTimer?.invalidate()
            tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
                guard let self, let rec = self.recorder, rec.isRecording else {
                    t.invalidate(); return
                }
                self.recordingSeconds = Int(rec.currentTime)
            }
        } catch {
            print("Recorder error → \(error)")
            activeAlert = .microphoneDenied        // show the same alert
        }
    }

    /// Upload the finished clip to your `addVoice` Cloud Function
    func uploadVoice() async throws {
      guard let rec = recorder else { throw NSError(domain: "no-recording", code: 0) }
      rec.stop()
      let data = try Data(contentsOf: rec.url)
      let b64  = data.base64EncodedString()

      let result = try await functions
                         .httpsCallable("addVoice")
                         .call(["audio": b64])
      guard let dict = result.data as? [String:Any],
            let vid  = dict["voice_id"] as? String
      else { throw NSError(domain: "uploadVoice", code: 0) }
      voiceID = vid
      recorder = nil
    }

    @Published var demoAudioURL: URL?
    /// Optional: fetch a short demo clip from ElevenLabs once voiceID exists
    func fetchDemoAudio() async throws -> URL? {
        // 1️⃣  Invoke the callable
        let result = try await Functions.functions()
                         .httpsCallable("getVoiceDemo")
                         .call()                               // no args needed

        // 2️⃣  Extract the base-64 payload
        guard let dict   = result.data as? [String: Any],
              let base64 = dict["audio"] as? String,
              let audioData = Data(base64Encoded: base64)
        else { return nil }

        // 3️⃣  Write it to a temp file and return the URL
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("demo-\(UUID().uuidString).mp3")

        try audioData.write(to: tmp, options: .atomic)
        demoAudioURL = tmp
        return tmp
    }
    
    // Give the view a way to jump to Settings
    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString),
              UIApplication.shared.canOpenURL(url)
        else { return }
        UIApplication.shared.open(url)
    }
    
    // MARK: – Alert
    @Published var activeAlert: PermissionAlert?
    
    enum PermissionAlert: Identifiable {
        case locationDenied, contactsDenied, microphoneDenied, notificationsDenied

        var id: Self { self }    // for .alert(item:)
        var message: String {
            switch self {
            case .locationDenied:
                return "HMU needs location access to show nearby friends.\nYou can turn it on in Settings."
            case .contactsDenied:
                return "HMU needs contacts permission to help you find friends.\nYou can turn it on in Settings."
            case .microphoneDenied:
                return "HMU needs microphone access to record your voice sample.\nTap “Settings” below and enable Microphone."
            case .notificationsDenied:
                return "HMU needs notifications permission to alert you about new messages.\nTap “Settings” below and enable Notifications."
            }
        }
    }

    //-- Helpers
    // MARK: – Private helpers
       private let locationManager = CLLocationManager()
       private let contactStore    = CNContactStore()

       // Call from your permission buttons
       func requestLocation() {
           switch CLLocationManager.authorizationStatus() {
           case .notDetermined:
               locationManager.requestWhenInUseAuthorization()
           case .authorizedAlways, .authorizedWhenInUse:
               locationGranted = true
           case .denied, .restricted:
               activeAlert = .locationDenied
           @unknown default: break
           }
       }

       func requestContacts() {
           let status = CNContactStore.authorizationStatus(for: .contacts)
           switch status {
           case .notDetermined:
               contactStore.requestAccess(for: .contacts) { granted, _ in
                   DispatchQueue.main.async {
                       self.contactsGranted = granted
                       if !granted { self.activeAlert = .contactsDenied }
                   }
               }
           case .authorized:
               contactsGranted = true
           case .denied, .restricted:
               activeAlert = .contactsDenied
           case .limited:
               contactsGranted = true
           @unknown default: break
           }
       }

       func requestNotifications() {
           let center = UNUserNotificationCenter.current()
           center.getNotificationSettings { settings in
               switch settings.authorizationStatus {
               case .authorized, .provisional, .ephemeral:
                   DispatchQueue.main.async { self.notificationsGranted = true }
               case .denied:
                   DispatchQueue.main.async { self.activeAlert = .notificationsDenied }
               case .notDetermined:
                   center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                       DispatchQueue.main.async {
                           self.notificationsGranted = granted
                           if granted {
                               UIApplication.shared.registerForRemoteNotifications()
                           } else {
                               self.activeAlert = .notificationsDenied
                           }
                       }
                   }
               @unknown default:
                   break
               }
           }
       }
    
    /// Re-read current authorisation states (call when returning to foreground)
       func refreshPermissions() {
           locationGranted = [.authorizedAlways, .authorizedWhenInUse]
               .contains(CLLocationManager.authorizationStatus())
           contactsGranted = CNContactStore.authorizationStatus(for: .contacts) == .authorized
           UNUserNotificationCenter.current().getNotificationSettings { settings in
               DispatchQueue.main.async {
                   self.notificationsGranted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional || settings.authorizationStatus == .ephemeral
               }
           }
       }

    func sendCode() async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PhoneAuthProvider.provider().verifyPhoneNumber(phoneNumber, uiDelegate: nil) { id, err in
                if let err { cont.resume(throwing: err); return }
                guard let id = id else {
                    cont.resume(throwing: NSError(domain: "phone-auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing verification ID"]))
                    return
                }
                self.verificationID = id
                cont.resume(returning: ())
            }
        }
    }

    /// Start phone verification to a specific E.164 number without mutating state until success
    func sendCode(to e164: String) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PhoneAuthProvider.provider().verifyPhoneNumber(e164, uiDelegate: nil) { id, err in
                if let err { cont.resume(throwing: err); return }
                guard let id = id else {
                    cont.resume(throwing: NSError(domain: "phone-auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing verification ID"]))
                    return
                }
                self.verificationID = id
                self.phoneNumber = e164   // persist only on success so UI shows the full number
                cont.resume(returning: ())
            }
        }
    }

    func signIn(with code: String) async throws {
        guard let vid = verificationID else { throw NSError(domain: "Missing verificationID", code: 0) }
        let cred = PhoneAuthProvider.provider().credential(withVerificationID: vid, verificationCode: code)
        _ = try await Auth.auth().signIn(with: cred)
    }

    func writeToFirestore() async throws {
        guard let uid = Auth.auth().currentUser?.uid else {
            print("❌ writeToFirestore → no currentUser")
            return
        }

        var avatarURLString: String? = nil
        if let img = profileImage {
            if let jpg = img.jpegData(compressionQuality: 0.85) {
                let ref = Storage.storage()
                    .reference()
                    .child("avatars/\(uid).jpg")
                do {
                    let metadata = StorageMetadata()
                    metadata.contentType = "image/jpeg"
                    _ = try await ref.putDataAsync(jpg, metadata: metadata)
                    avatarURLString = try await ref.downloadURL().absoluteString
                    self.avatarURL = URL(string: avatarURLString!)
                    print("✅ Avatar uploaded: \(avatarURLString!)")
                } catch {
                    print("❌ Failed to upload avatar: \(error)")
                    throw error
                }
            } else {
                print("❌ writeToFirestore → failed to convert profile image to JPEG")
            }
        }

        var data: [String: Any] = [
            "age"      : age      ?? NSNull(),
            "grade"    : grade    ?? NSNull(),
            "firstName": firstName,
            "lastName" : lastName,
            "gender"   : gender?.rawValue ?? NSNull(),
            "phone"    : phoneNumber,
            "school"   : school
        ]
        if let url = avatarURLString { data["avatarURL"] = url }

        try await Firestore.firestore()
            .collection("users")
            .document(uid)
            .setData(data, merge: true)
        
        print("✅ Firestore data written for user \(uid)")
    }


    
    // MARK: – Public helpers -----------------------------------------

    /// Pull the user profile from Firestore and hydrate the view-model
    func loadExistingProfile() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }

        do {
            let snap = try await Firestore.firestore()
                .collection("users").document(uid).getDocument()

            guard let d = snap.data() else { return }

            // Scalars
            age        = d["age"]        as? Int
            grade      = d["grade"]      as? Int
            firstName  = d["firstName"]  as? String ?? ""
            lastName   = d["lastName"]   as? String ?? ""
            gender     = Gender(rawValue:(d["gender"] as? String) ?? "")
            phoneNumber = d["phone"]     as? String ?? ""
            school      = d["school"]    as? String ?? ""

            // Voice
            voiceID = d["voice_id"] as? String

            // Avatar
            if let urlString = d["avatarURL"] as? String,
               let url       = URL(string: urlString) {
                avatarURL = url

                // fetch up to ~2 MB; adjust if needed
                let (data, _) = try await URLSession.shared.data(from: url)
                if let img = UIImage(data: data) {
                    profileImage = img
                }
            }
        } catch {
            print("loadExistingProfile → \(error)")
        }
    }

    /// Call a backend function to send a test push to the current user
    func sendTestNotification() async {
        do {
            _ = try await Functions.functions().httpsCallable("sendTestNotification").call([:])
            print("✅ Test notification requested")
        } catch {
            print("❌ Test notification error → \(error)")
        }
    }


    /// Blow away Auth + Firestore doc so you can run the flow again
    @MainActor
    func deleteAccountAndData() async {
        guard let user = Auth.auth().currentUser else { return }
        let uid = user.uid

        // 1️⃣ Always delete the Firestore doc first (fast & harmless)
        do {
            try await Firestore.firestore()
                     .collection("users").document(uid).delete()
        } catch {
            print("Firestore delete failed → \(error)")
        }

        // 2️⃣ Try direct client-side delete (works if login was “recent”)
        do {
            try await user.delete()
        } catch let err as NSError
            where err.code == AuthErrorCode.requiresRecentLogin.rawValue {

            // 3️⃣ Fallback → call admin Cloud Function (no “recent login” needed)
            do {
                try await Functions.functions()
                       .httpsCallable("deleteUserCompletely")
                       .call(["uid": uid])              // body is optional
            } catch {
                print("Admin delete failed → \(error)")
                return                                 // bail: nothing else to clean up
            }
        } catch {                                     // other client-side errors
            print("Client delete failed → \(error)")
        }

        // 4️⃣ Local sign-out & VM reset
        do { try Auth.auth().signOut() } catch { }
        reset()
    }

    /// Wipe the in-memory copy
    private func reset() {
        age = nil; grade = nil; gender = nil
        firstName = ""; lastName = ""; phoneNumber = ""; school = ""
        profileImage = nil; voiceID = nil; verificationID = nil
        locationGranted = false; contactsGranted = false
    }

    /// Sign the current user out locally and clear in-memory state
    func signOut() {
        do { try Auth.auth().signOut() } catch {
            print("Sign out failed → \(error)")
        }
        reset()
    }
}
