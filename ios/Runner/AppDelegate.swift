import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, ASWebAuthenticationPresentationContextProviding {
  private var login: ASWebAuthenticationSession?
  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }.first(where: { $0.isKeyWindow }) ?? ASPresentationAnchor()
  }
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let auth = FlutterMethodChannel(name: "airtrol/signin",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    auth.setMethodCallHandler { [weak self] call, result in
      guard let self = self, call.method == "open", let raw = call.arguments as? String,
        let url = URL(string: raw), url.scheme == "https",
        url.host == "ep-cool-block-bi7jeond.neonauth.c-5.ap-southeast-1.aws.neon.tech"
      else { result(nil); return }
      self.login?.cancel()
      let session = ASWebAuthenticationSession(url: url,
        callbackURLScheme: "com.nittinchughani.airtrol") { url, _ in
          DispatchQueue.main.async { result(url?.absoluteString) }
      }
      session.presentationContextProvider = self
      self.login = session
      if !session.start() { result(nil) }
    }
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
