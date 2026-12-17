import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  static let screenshotDefaultsKey = "witte_screenshot_restricted"

  private var privacyOverlay: UIVisualEffectView?

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    window?.makeKeyAndVisible()
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    showPrivacyOverlay()
    super.sceneWillResignActive(scene)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    hidePrivacyOverlay()
    window?.makeKeyAndVisible()
    super.sceneDidBecomeActive(scene)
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
