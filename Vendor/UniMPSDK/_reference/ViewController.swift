//
//  ViewController.swift
//  UniMPSwiftDemo
//
//  Created by Dcloud-M1 on 2021/11/17.
//

import UIKit
#warning ("This Swift project is a runtime example. See the Objective-C project for more examples.")
class ViewController: UIViewController,DCUniMPSDKEngineDelegate {

    let APPID1 = "__UNI__11E9B73"
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        
        DCUniMPSDKEngine.setDelegate(self)
        checkUniMPResoutce(appid: APPID1)
    }
    
    func checkUniMPResoutce(appid: String) -> Void {
        let wgtPath = Bundle.main.path(forResource: appid, ofType: "wgt") ?? ""
#warning ("isExistsUniMP: only checks for app resources at the runtime path. The host must manage bundled WGT versions and call releaseAppResourceToRunPathWithAppid after updating the bundled WGT.")
        if DCUniMPSDKEngine.isExistsUniMP(appid) {
            let version = DCUniMPSDKEngine.getUniMPVersionInfo(withAppid: appid)!
            let name = version["code"]!
            let code = version["code"]!
            print("Mini app \(appid) resources already exist. Version: name:\(name) code:\(code)")
        } else {
            do {
                try DCUniMPSDKEngine.installUniMPResource(withAppid: appid, resourceFilePath: wgtPath, password: nil)
                let version = DCUniMPSDKEngine.getUniMPVersionInfo(withAppid: appid)!
                let name = version["code"]!
                let code = version["code"]!
                print("✅ Mini app \(appid) resources deployed. Version: name:\(name) code:\(code)")
            } catch let err as NSError {
                print("❌ Failed to deploy resources for mini app \(appid): \(err)")
            }
        }
    }
    
    
    /// Opens the Uni mini app.
    @IBAction func openUniMP() {
        
        let configuration = DCUniMPConfiguration.init()
        configuration.enableBackground = true
        
        DCUniMPSDKEngine.openUniMP(APPID1, configuration: configuration) { instance, error in
            if instance != nil {
                print("Mini app opened successfully")
            } else {
                print(error as Any)
            }
        }
    }
    
    
    // MARK: - DCUniMPSDKEngineDelegate
    func uniMP(onClose appid: String) {
        print("Mini app \(appid) closed")
    }
    
    func defaultMenuItemClicked(_ appid: String, identifier: String) {
        print("defaultMenuItemClicked：\(appid) \(identifier)")
    }
    
    func splashView(forApp appid: String) -> UIView {
        let splashView:UIView = Bundle.main.loadNibNamed("SplashView", owner: self, options: nil)?.last as! UIView
        return splashView
    }

}

