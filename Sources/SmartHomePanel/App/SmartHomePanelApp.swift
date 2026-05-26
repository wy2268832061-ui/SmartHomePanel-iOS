import UIKit

@main class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ app: UIApplication, didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey:Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        let c = HAConfig.load()
        if c.isConfigured {
            window?.rootViewController = AnthologyMainVC(config: c)
        } else {
            window?.rootViewController = SetupViewController()
        }
        window?.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        window?.makeKeyAndVisible()
        return true
    }
}
