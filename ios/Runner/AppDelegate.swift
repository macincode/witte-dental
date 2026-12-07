import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let securityChannelName = "com.macincode.wittedental/security"
  private let screenshotDefaultsKey = "witte_screenshot_restricted"
  private var privacyOverlay: UIVisualEffectView?
  private var captureShieldView: UIView?

  private var isScreenshotRestricted: Bool {
    if UserDefaults.standard.object(forKey: screenshotDefaultsKey) == nil {
      return true
    }
    return UserDefaults.standard.bool(forKey: screenshotDefaultsKey)
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: securityChannelName,
        binaryMessenger: controller.binaryMessenger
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
          UserDefaults.standard.set(enabled, forKey: self.screenshotDefaultsKey)
          self.updateScreenCaptureShield()
          result(enabled)
        case "isScreenshotRestricted":
          result(self.isScreenshotRestricted)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(screenCaptureChanged),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
    updateScreenCaptureShield()

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    if isScreenshotRestricted {
      showPrivacyOverlay()
    }
    super.applicationWillResignActive(application)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    hidePrivacyOverlay()
    updateScreenCaptureShield()
    super.applicationDidBecomeActive(application)
  }

  @objc private func screenCaptureChanged() {
    updateScreenCaptureShield()
  }

  private func updateScreenCaptureShield() {
    guard isScreenshotRestricted, UIScreen.main.isCaptured else {
      captureShieldView?.removeFromSuperview()
      captureShieldView = nil
      return
    }
    guard captureShieldView == nil, let targetWindow = window else { return }
    let shield = UIView(frame: targetWindow.bounds)
    shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    shield.backgroundColor = UIColor.systemBackground
    let label = UILabel()
    label.text = "Screen capture is restricted to protect patient privacy."
    label.textAlignment = .center
    label.numberOfLines = 0
    label.translatesAutoresizingMaskIntoConstraints = false
    shield.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: shield.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: shield.centerYAnchor),
      label.leadingAnchor.constraint(greaterThanOrEqualTo: shield.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(lessThanOrEqualTo: shield.trailingAnchor, constant: -24),
    ])
    targetWindow.addSubview(shield)
    captureShieldView = shield
  }

  private func showPrivacyOverlay() {
    guard privacyOverlay == nil, let targetWindow = window else { return }
    let blur = UIBlurEffect(style: .systemMaterial)
    let view = UIVisualEffectView(effect: blur)
    view.frame = targetWindow.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    targetWindow.addSubview(view)
    privacyOverlay = view
  }

  private func hidePrivacyOverlay() {
    privacyOverlay?.removeFromSuperview()
    privacyOverlay = nil
  }
}
