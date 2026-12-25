import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let quick = FlutterMethodChannel(name: "airtrol/quick",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    SceneDelegate.channel = quick
    quick.setMethodCallHandler { call, result in
      switch call.method {
      case "initial":
        SceneDelegate.ready = true
        result(SceneDelegate.pending)
        SceneDelegate.pending = nil
      case "publish":
        let items = call.arguments as? [[String: String]] ?? []
        UIApplication.shared.shortcutItems = items.compactMap { entry in
          guard let id = entry["id"], let name = entry["name"] else { return nil }
          return UIApplicationShortcutItem(type: id, localizedTitle: name, localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(type: .favorite), userInfo: nil)
        }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}
