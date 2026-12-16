import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let securityChannelName = "com.macincode.wittedental/security"

  private var isScreenshotRestricted: Bool {
    if UserDefaults.standard.object(forKey: SceneDelegate.screenshotDefaultsKey) == nil {
      return true
    }
    return UserDefaults.standard.bool(forKey: SceneDelegate.screenshotDefaultsKey)
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: securityChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "setScreenshotRestriction":
        let args = call.arguments as? [String: Any]
        let enabled = (args?["enabled"] as? Bool) ?? true
        UserDefaults.standard.set(enabled, forKey: SceneDelegate.screenshotDefaultsKey)
        NotificationCenter.default.post(
          name: SceneDelegate.screenshotChangedNotification,
          object: nil
        )
        result(enabled)
      case "isScreenshotRestricted":
        result(self.isScreenshotRestricted)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
