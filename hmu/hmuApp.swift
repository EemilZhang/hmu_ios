import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseAppCheck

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
class AppDelegate: NSObject, UIApplicationDelegate {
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
    UIApplication.shared.registerForRemoteNotifications()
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
}

@main
struct hmuApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup { ContentView() }       // all UI lives in ContentView
    }
}
