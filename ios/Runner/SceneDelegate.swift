import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  static var pending: String?
  static var channel: FlutterMethodChannel?
  static var ready = false

  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    if connectionOptions.urlContexts.contains(where: { $0.url.absoluteString == "airtrol://favorite" }) {
      Self.pending = "favorite"
    }
    if let item = connectionOptions.shortcutItem {
      Self.pending = item.type
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts urls: Set<UIOpenURLContext>) {
    if urls.contains(where: { $0.url.absoluteString == "airtrol://favorite" }) {
      if Self.ready { Self.channel?.invokeMethod("open", arguments: "favorite") }
      else { Self.pending = "favorite" }
    } else {
      super.scene(scene, openURLContexts: urls)
    }
  }

  override func windowScene(_ windowScene: UIWindowScene,
                            performActionFor shortcutItem: UIApplicationShortcutItem,
                            completionHandler: @escaping (Bool) -> Void) {
    if Self.ready {
      Self.channel?.invokeMethod("open", arguments: shortcutItem.type)
    } else {
      Self.pending = shortcutItem.type
    }
    completionHandler(true)
  }
}
