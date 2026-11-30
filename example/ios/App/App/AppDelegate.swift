import UIKit
import WebKit
import Capacitor

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Evidence-only hook so CI can change the icon. Drop it before an upstream pull request.
        evidenceChangeIconIfRequested()
        return true
    }

    private func evidenceChangeIconIfRequested() {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "--evidence-change-icon"), flag + 1 < args.count else {
            return
        }
        let iconName = args[flag + 1]
        guard ["ionic", "stencil", "ionitron"].contains(iconName) else {
            evidenceRecord("EVIDENCE_ICON_ERR rejected name \(iconName)")
            return
        }
        evidenceRecord("EVIDENCE_ICON_REQUEST \(iconName)")
        // Poll on the main actor. The previous timer closures read
        // alternateIconName off the actor and never managed to append a line.
        DispatchQueue.main.async {
            Task { @MainActor in
                self.evidencePollTick(attempt: 0)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            self.evidenceInvokeChange(iconName, attempt: 0)
        }
    }

    @MainActor
    private func evidencePollTick(attempt: Int) {
        evidenceRecord("EVIDENCE_POLL_TICK \(attempt)")
        let current = UIApplication.shared.alternateIconName ?? "nil"
        evidenceRecord("EVIDENCE_NATIVE_ICON \(current)")
        if let webView = evidenceBridge()?.webView {
            webView.evaluateJavaScript(
                "(function(){ return window.__evidenceGetName || ''; })()"
            ) { result, _ in
                let value = result as? String ?? ""
                if !value.isEmpty {
                    self.evidenceRecord("EVIDENCE_GETNAME \(value)")
                }
            }
        }
        guard attempt < 40 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            Task { @MainActor in
                self.evidencePollTick(attempt: attempt + 1)
            }
        }
    }

    private func evidenceInvokeChange(_ iconName: String, attempt: Int) {
        guard let bridge = evidenceBridge() else {
            if attempt < 12 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    self.evidenceInvokeChange(iconName, attempt: attempt + 1)
                }
            } else {
                evidenceRecord("EVIDENCE_ICON_ERR bridge not ready")
            }
            return
        }
        let js = """
        (function(){
          if (!window.Capacitor || !window.Capacitor.Plugins || !window.Capacitor.Plugins.AppIcon) { return 'wait'; }
          var disable = ['ionic','stencil','ionitron'].filter(function(n){ return n !== '\(iconName)'; });
          window.Capacitor.Plugins.AppIcon.change({name:'\(iconName)', disable: disable, suppressNotification: true})
            .then(function(){ return window.Capacitor.Plugins.AppIcon.getName(); })
            .then(function(r){
              var name = (r && r.value) ? String(r.value) : 'nil';
              window.__evidenceGetName = name;
              console.log('EVIDENCE_GETNAME ' + name);
            })
            .catch(function(e){ console.log('EVIDENCE_ICON_ERR ' + (e && e.message ? e.message : e)); });
          return 'called';
        })()
        """
        bridge.webView?.evaluateJavaScript(js) { result, error in
            if let error {
                self.evidenceRecord("EVIDENCE_ICON_ERR eval \(error.localizedDescription)")
            }
            let value = result as? String ?? String(describing: result ?? "nil")
            self.evidenceRecord("EVIDENCE_ICON_EVAL \(value)")
            if value.contains("wait"), attempt < 12 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    self.evidenceInvokeChange(iconName, attempt: attempt + 1)
                }
            }
        }
    }

    private func evidenceRecord(_ line: String) {
        NSLog("%@", line)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("evidence-icon.txt")
        let data = Data((line + "\n").utf8)
        if FileManager.default.fileExists(atPath: url.path), let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    private func evidenceBridge() -> CAPBridgeProtocol? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows {
                if let root = window.rootViewController, let bridge = findBridge(in: root) {
                    return bridge.bridge
                }
            }
        }
        return nil
    }

    private func findBridge(in viewController: UIViewController) -> CAPBridgeViewController? {
        if let bridgeViewController = viewController as? CAPBridgeViewController {
            return bridgeViewController
        }
        for child in viewController.children {
            if let found = findBridge(in: child) {
                return found
            }
        }
        return nil
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        ApplicationDelegateProxy.shared.application(application, supportedInterfaceOrientationsFor: window)
    }
}
