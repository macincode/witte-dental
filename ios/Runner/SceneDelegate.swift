import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  static let screenshotChangedNotification = Notification.Name(
    "WitteScreenshotRestrictionChanged"
  )
  static let screenshotDefaultsKey = "witte_screenshot_restricted"

  private var privacyOverlay: UIVisualEffectView?
  private var captureShieldView: UIView?
  private var captureObserver: NSObjectProtocol?
  private var restrictionObserver: NSObjectProtocol?

  private var isScreenshotRestricted: Bool {
    if UserDefaults.standard.object(forKey: Self.screenshotDefaultsKey) == nil {
      return true
    }
    return UserDefaults.standard.bool(forKey: Self.screenshotDefaultsKey)
  }

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    window?.makeKeyAndVisible()

    captureObserver = NotificationCenter.default.addObserver(
      forName: UIScreen.capturedDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.updateScreenCaptureShield()
    }

    restrictionObserver = NotificationCenter.default.addObserver(
      forName: Self.screenshotChangedNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.updateScreenCaptureShield()
    }

    updateScreenCaptureShield()
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    if let obs = captureObserver {
      NotificationCenter.default.removeObserver(obs)
      captureObserver = nil
    }
    if let obs = restrictionObserver {
      NotificationCenter.default.removeObserver(obs)
      restrictionObserver = nil
    }
    super.sceneDidDisconnect(scene)
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    showPrivacyOverlay()
    super.sceneWillResignActive(scene)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    hidePrivacyOverlay()
    window?.makeKeyAndVisible()
    updateScreenCaptureShield()
    super.sceneDidBecomeActive(scene)
  }

  private func updateScreenCaptureShield() {
    let isCaptured = window?.windowScene?.screen.isCaptured ?? UIScreen.main.isCaptured
    guard isScreenshotRestricted, isCaptured else {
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
      label.leadingAnchor.constraint(
        greaterThanOrEqualTo: shield.leadingAnchor,
        constant: 24
      ),
      label.trailingAnchor.constraint(
        lessThanOrEqualTo: shield.trailingAnchor,
        constant: -24
      ),
    ])

    targetWindow.addSubview(shield)
    captureShieldView = shield
  }

  private func showPrivacyOverlay() {
    guard privacyOverlay == nil, let targetWindow = window else { return }
    let blur = UIBlurEffect(style: .systemUltraThinMaterial)
    let view = UIVisualEffectView(effect: blur)
    view.frame = targetWindow.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.isUserInteractionEnabled = false

    let badge = UIImageView(image: UIImage(systemName: "lock.shield.fill"))
    badge.tintColor = UIColor.systemBlue
    badge.contentMode = .scaleAspectFit
    badge.translatesAutoresizingMaskIntoConstraints = false

    let caption = UILabel()
    caption.text = "Witte Dental • Privacy Protected"
    caption.font = UIFont.preferredFont(forTextStyle: .footnote)
    caption.textColor = UIColor.secondaryLabel
    caption.textAlignment = .center
    caption.translatesAutoresizingMaskIntoConstraints = false

    view.contentView.addSubview(badge)
    view.contentView.addSubview(caption)
    NSLayoutConstraint.activate([
      badge.widthAnchor.constraint(equalToConstant: 48),
      badge.heightAnchor.constraint(equalToConstant: 48),
      badge.centerXAnchor.constraint(equalTo: view.contentView.centerXAnchor),
      badge.centerYAnchor.constraint(
        equalTo: view.contentView.centerYAnchor,
        constant: -14
      ),
      caption.topAnchor.constraint(equalTo: badge.bottomAnchor, constant: 10),
      caption.centerXAnchor.constraint(equalTo: view.contentView.centerXAnchor),
    ])

    targetWindow.addSubview(view)
    privacyOverlay = view
  }

  private func hidePrivacyOverlay() {
    privacyOverlay?.removeFromSuperview()
    privacyOverlay = nil
  }
}
