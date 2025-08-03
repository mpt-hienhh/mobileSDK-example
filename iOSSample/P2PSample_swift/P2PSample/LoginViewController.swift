//
//  FirstViewController.m
//  SIPSample
//

//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//
import Foundation

class LoginViewController: UIViewController, UITextFieldDelegate, IPTableViewControllerDelegate {
    var portSIPSDK: PortSIPSDK!
    @IBOutlet var activityIndicator: UIActivityIndicatorView!
    @IBOutlet var viewStatus: UIView!
    @IBOutlet var labelStatus: UILabel!
    @IBOutlet var labelDebugInfo: UILabel!
    @IBOutlet var textSIPserver: UITextField!
    @IBOutlet var textSIPPort: UITextField!
    var SIPInitialized: Bool = false
    var SIPRegistered: Bool = false

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view, typically from a nib.
        textSIPserver.delegate = self
        textSIPPort.delegate = self

        SIPInitialized = false
        SIPRegistered = false

        labelDebugInfo.text = "PortSIP VoIP SDK for iOS"

        textSIPserver.text = IPTableViewController.testGetIPAddress()
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

    func keyboardWillShow(_: Notification) {
        var frame = view.frame
        frame.size = CGSize(width: frame.size.width, height: frame.size.height - 216.0)
        UIView.beginAnimations("Curl", context: nil)
        UIView.setAnimationDuration(0.30)
        UIView.setAnimationDelegate(self)
        view.frame = frame
        UIView.commitAnimations()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        // When the user presses return, take focus away from the text field so that the keyboard is dismissed.
        let animationDuration: TimeInterval = 0.30
        UIView.beginAnimations("ResizeForKeyboard", context: nil)
        UIView.setAnimationDuration(animationDuration)
        let rect = CGRect(x: 0.0, y: 0.0, width: view.frame.size.width, height: view.frame.size.height)
        view.frame = rect
        UIView.commitAnimations()
        textField.resignFirstResponder()
        return true
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        let frame = textField.frame
        let offset = frame.origin.y + 32 - (view.frame.size.height - 216.0)
        let animationDuration: TimeInterval = 0.30
        UIView.beginAnimations("ResizeForKeyBoard", context: nil)
        UIView.setAnimationDuration(animationDuration)

        let width = view.frame.size.width
        let height = view.frame.size.height

        if offset > 0 {
            let rect = CGRect(x: 0.0, y: -offset, width: width, height: height)
            view.frame = rect
        }
        UIView.commitAnimations()
    }

    @IBAction func onOnlineButtonClick(_: AnyObject) {
        if SIPInitialized {
            labelDebugInfo.text = "You already Initialized, UnInitialize first!"
            return
        }

        activityIndicator.startAnimating()

        let kUserName = "P2P"
        let kPassword = "P2P"
        var kUserDomain = ""
        let kSIPAddress = textSIPserver.text
        //    NSLog(@"%@", kSIPAddress);
        let kSIPPort = Int(textSIPPort.text!)

        if kUserName.count < 1 {
            showAlterViewWith(title:"Information", message: "Please enter user name!")
            return
        }

        if kPassword.count < 1 {
            showAlterViewWith(title:"Information", message: "Please enter password")
            return
        }

        if kSIPAddress!.count < 1 {
            showAlterViewWith(title:"Information", message: "Please enter SIP Server!")
            return
        }

        var ret = portSIPSDK.initialize(TRANSPORT_UDP, localIP: kSIPAddress, localSIPPort: Int32(kSIPPort!), loglevel: PORTSIP_LOG_NONE, logPath: nil, maxLine: 8, agent: "PortSIP SDK for IOS", audioDeviceLayer: 0, videoDeviceLayer: 0, tlsCertificatesRootPath: "", tlsCipherList: "", verifyTLSCertificate: false,
                                        dnsServers:"")
        if ret != 0 {
            portSIPSDK.unInitialize()
            NSLog("initialize failure ErrorCode = %d", ret)
            return
        }

        if kUserDomain.count < 1 {
            kUserDomain = kSIPAddress!
        }

        ret = portSIPSDK.setUser(kUserName, displayName: "", authName: "", password: kPassword, userDomain: "", sipServer: "", sipServerPort: 0, stunServer: "", stunServerPort: 0, outboundServer: "", outboundServerPort: 0)

        if ret != 0 {
            NSLog("setUser failure ErrorCode = %d", ret)
            return
        }

        let rt = portSIPSDK.setLicenseKey("PORTSIP_TEST_LICENSE")
        if rt == ECoreTrialVersionLicenseKey {
            showAlterViewWith(title:"Warnning", message: "This trial version SDK just allows short conversation, you can't heairng anyting after 2-3 minutes, contact us: sales@portsip.com to buy official version.")
        } else if rt == ECoreWrongLicenseKey {
            showAlterViewWith(title:"Error", message: "The wrong license key was detected, please check with sales@portsip.com or support@portsip.com")

            portSIPSDK.unInitialize()
            NSLog("setLicenseKey failure ErrorCode = %d", rt)
            return
        }

        labelDebugInfo.text = "Initialize success"
        viewStatus.backgroundColor = UIColor.green
        activityIndicator.stopAnimating()
        labelStatus.text = "Initialize success"

        portSIPSDK.addAudioCodec(AUDIOCODEC_OPUS)
        portSIPSDK.addAudioCodec(AUDIOCODEC_G729)
        portSIPSDK.addAudioCodec(AUDIOCODEC_PCMA)
        portSIPSDK.addAudioCodec(AUDIOCODEC_PCMU)

        // portSIPSDK.addAudioCodec(AUDIOCODEC_GSM);
        // portSIPSDK.addAudioCodec(AUDIOCODEC_ILBC);
        // portSIPSDK.addAudioCodec(AUDIOCODEC_AMR);
        // portSIPSDK.addAudioCodec(AUDIOCODEC_SPEEX);
        // portSIPSDK.addAudioCodec(AUDIOCODEC_SPEEXWB);
        portSIPSDK.addAudioCodec(AUDIOCODEC_DTMF)

        portSIPSDK.addVideoCodec(VIDEO_CODEC_H264)
        portSIPSDK.addVideoCodec(VIDEO_CODEC_VP8)
        portSIPSDK.addVideoCodec(VIDEO_CODEC_VP9)

        portSIPSDK.setVideoBitrate(-1, bitrateKbps: 500) // video send bitrate,500kbps
        portSIPSDK.setVideoFrameRate(-1, frameRate: 10)
        portSIPSDK.setVideoResolution(352, height: 288)
        portSIPSDK.setAudioSamples(20, maxPtime: 60) // ptime 20

        // 1 funcFrontCamra 0 funcBackCamra
        portSIPSDK.setVideoDeviceId(1)

        // enable video RTCP nack
        portSIPSDK.setVideoNackStatus(true)

        // enable srtp
        // portSIPSDK.setSrtpPolicy:SRTP_POLICY_FORCE);

        var sipURL = ""
        if kSIPPort == 5060 {
            sipURL = "sip:\(kUserName):\(kUserDomain)"
        } else {
            sipURL = "sip:\(kUserName):\(kUserDomain)\(String(describing: kSIPPort))"
        }
        let appDelegate = UIApplication.shared.delegate as! AppDelegate
        appDelegate.sipURL = sipURL

        SIPInitialized = true
    }

    @IBAction func onOfflineButtonClick(_: AnyObject) {
        if SIPInitialized {
            //        [mPortSIPSDK unRegisterServer);
            portSIPSDK.unInitialize()
            viewStatus.backgroundColor = UIColor.red
            labelStatus.text = "unInitialize"
            labelDebugInfo.text = "unInitialize"

            SIPRegistered = false
            SIPInitialized = false
        }
    }

    override func prepare(for segue: UIStoryboardSegue, sender _: Any?) {
        if segue.identifier == "IP" {
            let nav = segue.destination as! UINavigationController
            let ipTableView = nav.viewControllers[0] as! IPTableViewController
            ipTableView.delegate = self
        }
    }

    func done(_ ip: String) {
        textSIPserver.text = ip
        dismiss(animated: true, completion: nil)
    }

    func onRegisterSuccess(_: Int, withStatusText _: String) {}

    func onRegisterFailure(_: Int, withStatusText _: String) {}

    func showAlterViewWith(title: String, message: String) {
        //create alertcontroller object
        let alertView = UIAlertController(title: title, message: message, preferredStyle: .alert)
        //add action
        alertView.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))

        present(alertView, animated: true)
    }
}
