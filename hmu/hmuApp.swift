import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseAppCheck
import FirebaseFirestore
import FirebaseMessaging
import UserNotifications

class YourAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
  func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
    if #available(iOS 14.0, *) {
      return AppAttestProvider(app: app)
    } else {
      return DeviceCheckProvider(app: app)
    }
  }
}


// MARK: - AppDelegate (unchanged except for tidy formatting)
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    
    // 1️⃣ Set App Check provider *before* configuring Firebase
    #if DEBUG
      AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
    #else
      let providerFactory = YourAppCheckProviderFactory()
      AppCheck.setAppCheckProviderFactory(providerFactory)      
    #endif

    // 2️⃣ Now configure Firebase
    FirebaseApp.configure()

    // 3️⃣ (Optional) auto‐refresh and APNS registration
    AppCheck.appCheck().isTokenAutoRefreshEnabled = true

    // Notifications: set delegates early
    UNUserNotificationCenter.current().delegate = self
    Messaging.messaging().delegate = self

    // Register with APNs (actual permission is requested from UI flow)
    UIApplication.shared.registerForRemoteNotifications()

    // Force-fetch FCM token once on launch for reliability
    Messaging.messaging().token { token, error in
      if let error = error { print("[FCM] token fetch error → \(error)") }
      if let token = token, !token.isEmpty {
        print("[FCM] fetched token = \(token)")
        self.storeFCMToken(token)
      }
    }

    // Keep FCM token synced to Firestore when auth state changes
    Auth.auth().addStateDidChangeListener { _, user in
      guard user != nil else { return }
      if let token = Messaging.messaging().fcmToken, !token.isEmpty {
        self.storeFCMToken(token)
      }
    }
    return true
  }

  func application(_ application: UIApplication,
                   didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    #if DEBUG
      let apnsType: AuthAPNSTokenType = .sandbox
    #else
      let apnsType: AuthAPNSTokenType = .prod
    #endif

    Auth.auth().setAPNSToken(deviceToken, type: apnsType)
    // Bridge APNs token to FCM
    Messaging.messaging().apnsToken = deviceToken
  }
    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        if Auth.auth().canHandleNotification(userInfo) {
            completionHandler(.noData); return
        }
        completionHandler(.newData)
    }

    func application(_ app: UIApplication,
                     open url: URL,
                     options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        Auth.auth().canHandle(url)
    }

    // MARK: - UNUserNotificationCenterDelegate
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
      // Suppress foreground banner if the matching clone chat is currently open
      let info = notification.request.content.userInfo
      let otherUid = (info["otherUid"] as? String) ?? (info["cloneOwnerId"] as? String)
      let cid      = (info["cid"] as? String) ?? (info["conversationId"] as? String)
      let openOwnerMatch = ChatSessionTracker.shared.isOpenChat(cloneOwnerId: otherUid)
      let openCidMatch   = ChatSessionTracker.shared.isOpenChat(conversationId: cid)
      print("[Notif] willPresent: otherUid=\(otherUid ?? "nil") cid=\(cid ?? "nil") openOwnerMatch=\(openOwnerMatch) openCidMatch=\(openCidMatch)")

      if openOwnerMatch || openCidMatch {
        completionHandler([]) // no banner/list/sound/badge when already viewing the conversation
        return
      }
      completionHandler([.banner, .list, .sound, .badge])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
      let info = response.notification.request.content.userInfo
      let otherUid = info["otherUid"] as? String
      let cid = info["cid"] as? String
      if otherUid != nil {
        NotificationCenter.default.post(name: .openChat,
                                        object: nil,
                                        userInfo: ["otherUid": otherUid!, "cid": cid ?? ""]) 
      }
      completionHandler()
    }

    // MARK: - MessagingDelegate
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
      guard let token = fcmToken, !token.isEmpty else { return }
      print("[FCM] registration token = \(token)")
      storeFCMToken(token)
    }

    // Persist token for the signed-in user; supports multi-device via map
    private func storeFCMToken(_ token: String) {
      guard let uid = Auth.auth().currentUser?.uid else { return }
      let data: [String: Any] = [
        "fcmToken": token,
        "fcmTokens": [token: true]
      ]
      Firestore.firestore()
        .collection("users")
        .document(uid)
        .setData(data, merge: true) { err in
          if let err = err { print("[FCM] failed saving token → \(err)") }
        }
    }
}

// MARK: - Cross-app notifications
extension Notification.Name {
  static let openChat = Notification.Name("OpenChat")
}

@main
struct hmuApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup { ContentView() }       // all UI lives in ContentView
    }
}
