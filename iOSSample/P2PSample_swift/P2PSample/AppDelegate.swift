//
//  AppDelegate.swift
//  SipSample
//
//  Created by portsip on 16/7/19.
//  Copyright © 2016 portsip. All rights reserved.
//

import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate, UIAlertViewDelegate, PortSIPEventDelegate, LineViewControllerDelegate {
 

    var window: UIWindow?
    var sipRegistered = false
    var portSIPSDK: PortSIPSDK!
    var mSoundService: SoundService!
//    var internetReach:Reachability!;

    var sipURL: String?
    var isConference: Bool!
    var conferenceId: Int32!
    var loginViewController: LoginViewController!
    var numpadViewController: NumpadViewController!
    var videoViewController: VideoViewController!
    var imViewController: IMViewController!
    var settingsViewController: SettingsViewController!
    //
    var sessionArray: [Session]! = []
    var activeLine: Int!
    //    var BOOL        sipRegistered;

    func applicationDidFinishLaunching(_: UIApplication) {}

    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        portSIPSDK = PortSIPSDK()
        portSIPSDK.delegate = self
        mSoundService = SoundService()

        for _ in 0 ..< MAX_LINES {
            sessionArray.append(Session())
        }

        activeLine = 0

        sipRegistered = false
        isConference = false


        let notifiCenter = UNUserNotificationCenter.current()
        notifiCenter.requestAuthorization(options: [.alert, .sound, .badge]) { accepted, _ in

            if !accepted {
                print("Permission granted: \(accepted)")
            }
        }

        
        let tabBarController = window?.rootViewController as! UITabBarController

//        let longinbase = tabBarController.viewControllers![0] as! UINavigationController;
        loginViewController = tabBarController.viewControllers![0] as? LoginViewController
        numpadViewController = tabBarController.viewControllers![1] as? NumpadViewController
        videoViewController = tabBarController.viewControllers![2] as? VideoViewController
        imViewController = tabBarController.viewControllers![3] as? IMViewController
        settingsViewController = tabBarController.viewControllers![4] as? SettingsViewController

        loginViewController.portSIPSDK = portSIPSDK

        videoViewController.portSIPSDK = portSIPSDK
        imViewController.portSIPSDK = portSIPSDK
        settingsViewController.portSIPSDK = portSIPSDK

        return true
    }

    func applicationDidEnterBackground(_: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.

        // Disable to save battery, or when you don't need incoming calls while APP is in background.
        // When you need background, TCP and TLS SIP transport is save battery, UDP takes more battery
        portSIPSDK.startKeepAwake()
    }

    func applicationWillEnterForeground(_: UIApplication) {
        // Called as part of the transition from the background to the inactive state; here you can undo many of the changes made on entering the background.
        portSIPSDK.stopKeepAwake()
    }

    func applicationWillTerminate(_: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }

    func postNotification(title:String,body:String, sound:UNNotificationSound?, trigger: UNNotificationTrigger?){
        // Configure the notification's payload.
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = sound
        
        let request = UNNotificationRequest(identifier: "FiveSecond", content: content, trigger: trigger)
        let center = UNUserNotificationCenter.current()
        center.add(request) { (error : Error?) in
            if error != nil {
                // Handle any errors
            }
        }
    }
    
    // PortSIPEventDelegate
    func onRegisterSuccess(_ statusText: String!, statusCode: Int32, sipMessage: String!) {
        sipRegistered = true
        loginViewController.onRegisterSuccess(Int(statusCode), withStatusText:  statusText)
    }

    
    func onRegisterFailure(_ statusText: String!, statusCode: Int32, sipMessage: String!) {
        sipRegistered = false
        loginViewController.onRegisterFailure(Int(statusCode), withStatusText: statusText)
    }

    // Call Event
    
    
    func onInviteIncoming(_ sessionId: Int, callerDisplayName: String!, caller: String!, calleeDisplayName: String!, callee: String!, audioCodecs: String!, videoCodecs: String!, existsAudio: Bool, existsVideo: Bool, sipMessage: String!) {
 

        var index = -1
        for i in 0 ..< MAX_LINES {
            if !sessionArray[Int(i)].sessionState,
                !sessionArray[Int(i)].recvCallState {
                sessionArray[Int(i)].recvCallState = true
                index = Int(i)
                break
            }
        }

        if index == -1 {
            portSIPSDK.rejectCall(sessionId, code: 486)
            return
        }

        sessionArray[index].sessionId = sessionId
        sessionArray[index].videoState = existsVideo
        numpadViewController.setStatusText("Incoming call:\(caller!) on line \(index)")

        mSoundService.playRingTone()

        if UIApplication.shared.applicationState == UIApplication.State.background {

            postNotification(title: "SIPSample", body: "Call from <\(callerDisplayName!)>\(caller!) on line \(index)", sound:nil, trigger: nil)
        }
        
        let alertController = UIAlertController(title: "Incoming Call", message: "Call from <\(callerDisplayName!)>\(caller!) on line \(index)", preferredStyle: .alert);


        
        if existsVideo { // video call
            
            let reject = UIAlertAction(title: "Reject", style: .default, handler:{ action in self.processCall(accept: false, video: true, index: index)})
            let audio = UIAlertAction(title: "Audio", style: .default, handler:{action in self.processCall(accept: true, video: false, index: index)})
            let video = UIAlertAction(title: "Video", style: .default, handler:{action in self.processCall(accept: true, video: true, index: index)})
            alertController.addAction(reject)
            alertController.addAction(audio)
            alertController.addAction(video)
        } else {
            let reject = UIAlertAction(title: "Reject", style: .default, handler: {action in self.processCall(accept: false, video: false, index: index)})
            let answer = UIAlertAction(title: "Answer", style: .default, handler: {action in self.processCall(accept: true, video: false, index: index)})
            alertController.addAction(reject)
            alertController.addAction(answer)
        }
        
        let tabBarController = window?.rootViewController as! UITabBarController
        tabBarController.present(alertController, animated: true)
    }

    func onInviteTrying(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Call is trying on line \(index)")
    }


    
    func onInviteSessionProgress(_ sessionId: Int, audioCodecs: String!, videoCodecs: String!, existsEarlyMedia: Bool, existsAudio: Bool, existsVideo: Bool, sipMessage: String!) {

        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        if existsEarlyMedia {
            // Checking does this call has video
            if existsVideo {
                // This incoming call has video
                // If more than one codecs using, then they are separated with "#",
                // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by yourself.
            }

            if existsAudio {
                // If more than one codecs using, then they are separated with "#",
                // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by yourself.
            }
        }

        sessionArray[index].existEarlyMedia = existsEarlyMedia

        numpadViewController.setStatusText("Call session progress on line \(index)")
    }


    
    func onInviteRinging(_ sessionId: Int, statusText: String!, statusCode: Int32, sipMessage: String!) {

        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        if !sessionArray[index].existEarlyMedia {
            // No early media, you must play the local WAVE file for ringing tone
            mSoundService.playRingBackTone()
        }

        numpadViewController.setStatusText("Call ringing on line \(index)")
    }

    func onInviteAnswered(_ sessionId: Int, callerDisplayName: String!, caller: String!, calleeDisplayName: String!, callee: String!, audioCodecs: String!, videoCodecs: String!, existsAudio: Bool, existsVideo: Bool, sipMessage: String!) {
    
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        // If more than one codecs using, then they are separated with "#",
        // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by yourself.
        // Checking does this call has video
        if existsVideo {
            videoViewController.onStartVideo(sessionId)
        }

        if existsAudio {}

        sessionArray[index].sessionState = true
        sessionArray[activeLine].videoState = existsVideo

        numpadViewController.setStatusText("Call Established on line  \(index)")

        // If this is the refer call then need set it to normal
        if sessionArray[index].isReferCall {
            sessionArray[index].isReferCall = false
            sessionArray[index].originCallSessionId = -1
        }

        ///todo: joinConference(index);
        if isConference != nil, isConference {
            joinToConference(sessionId)
        }
        mSoundService.stopRingBackTone()
    }

    func onInviteFailure(_ sessionId: Int, callerDisplayName: String!, caller: String!, calleeDisplayName: String!, callee: String!, reason: String!, code: Int32, sipMessage: String!) {
        if(sessionId==INVALID_SESSION_ID){
            NSLog("This is an invalidate session from \(caller!).reason=\(reason!)");
            return
        }
        
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Failed to call on line  \(index),\(reason!)(\(code))")

        if sessionArray[index].isReferCall {
            // Take off the origin call from HOLD if the refer call is failure
            var originIndex = -1
            for i in LINE_BASE ..< MAX_LINES {
                // Looking for the origin call
                if sessionArray[Int(i)].sessionId == sessionArray[index].originCallSessionId {
                    originIndex = Int(i)
                    break
                }
            }

            if originIndex != -1 {
                numpadViewController.setStatusText("Call failure on line  \(index),\(reason!)(\(code))")

                // Now take off the origin call
                portSIPSDK.unHold(sessionArray[index].originCallSessionId)

                sessionArray[originIndex].holdState = false

                // Switch the currently line to origin call line
                activeLine = originIndex

                NSLog("Current line is: \(activeLine!)")
            }
        }

        sessionArray[index].reset()

        mSoundService.stopRingTone()
        mSoundService.stopRingBackTone()
        setLoudspeakerStatus(true)
    }

    func onInviteUpdated(_ sessionId: Int, audioCodecs: String!, videoCodecs: String!, screenCodecs: String!, existsAudio: Bool, existsVideo: Bool, existsScreen: Bool, sipMessage: String!) {

        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        // Checking does this call has video
        if existsVideo {
            videoViewController.onStartVideo(sessionId)
        }
        if existsAudio {}

        numpadViewController.setStatusText("The call has been updated on line \(index)")
    }

    func onInviteConnected(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("The call is connected on line \(index)")
        if sessionArray[index].videoState {
            setLoudspeakerStatus(true)
        } else {
            setLoudspeakerStatus(false)
        }
        NSLog("onInviteConnected...")
    }

    func onInviteBeginingForward(_ forwardTo: String!) {

        numpadViewController.setStatusText("Call has been forward to:\(forwardTo!)")
    }

    func onDialogStateUpdated(_ BLFMonitoredUri: String!, blfDialogState BLFDialogState: String!, blfDialogId BLFDialogId: String!, blfDialogDirection BLFDialogDirection: String!) {
        
        NSLog("The user \(BLFMonitoredUri!) dialog state is updated:\(BLFDialogState!), dialog id: \(BLFDialogId!), direction:\(BLFDialogDirection!)")
    }

    func onInviteClosed(_ sessionId: Int, sipMessage: String!) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Call closed by remote on line \(index)")

        if sessionArray[index].videoState {
            videoViewController.onStopVideo(sessionId)
        }

        sessionArray[index].reset()

        mSoundService.stopRingTone()
        mSoundService.stopRingBackTone()
        // Setting speakers for sound output (The system default behavior)
        setLoudspeakerStatus(true)
        NSLog("onInviteClosed...")
    }

    func onRemoteHold(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Placed on hold by remote on line \(index)")
    }

    func onRemoteUnHold(_ sessionId: Int, audioCodecs: String!, videoCodecs: String!, existsAudio: Bool, existsVideo: Bool) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Take off hold by remote on line  \(index)")
    }

    // Transfer Event
    func onReceivedRefer(_ sessionId: Int, referId: Int, to: String!, from: String!, referSipMessage:String!){

        let index = findSession(sessionId)
        if index == -1 { // Not found the refer session, reject refer.
            portSIPSDK.rejectRefer(referId)
            return
        }

        numpadViewController.setStatusText("Received the refer on line \(index), refer to \(to!)")

        // auto accept refer
        let referSessionId = portSIPSDK.acceptRefer(referId, referSignaling: referSipMessage)
        if referSessionId <= 0 {
            numpadViewController.setStatusText("Failed to accept the refer.")
        } else {
            portSIPSDK.hangUp(sessionArray[index].sessionId)
            sessionArray[index].reset()

            sessionArray[index].sessionId = referSessionId
            sessionArray[index].sessionState = true
            sessionArray[index].isReferCall = true
            sessionArray[index].originCallSessionId = sessionArray[index].sessionId

            numpadViewController.setStatusText("Accepted the refer, new call is trying on line \(index)")
        }

        /* if you want to reject Refer
         [mPortSIPSDK rejectRefer:referId);
         [numpadViewController setStatusText("Rejected the the refer.");
         */
    }

    func onReferAccepted(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Line \(index), the REFER was accepted.")
    }


    func onReferRejected(_ sessionId: Int, reason: String!, code: Int32) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Line \(index), the REFER was rejected.")
    }

    func onTransferTrying(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Transfer trying on line \(index)")
    }

    func onTransferRinging(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Transfer ringing on line \(index)")
    }

    func onACTVTransferSuccess(_ sessionId: CLong) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Transfer succeeded on line \(index)")

        // Transfer has success, hangup call.
        portSIPSDK.hangUp(sessionId)
    }


    func onACTVTransferFailure(_ sessionId: Int, reason: String!, code: Int32) {

        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Failed to transfer on line \(index)")
    }

    // Signaling Event
    func onReceivedSignaling(_ sessionId: Int, message: String!) {
        // This event will be fired when the SDK received a SIP message
        // you can use signaling to access the SIP message.
    }

    func onSendingSignaling(_ sessionId: Int, message: String!) {
        // This event will be fired when the SDK sent a SIP message
        // you can use signaling to access the SIP message.
    }

    func onWaitingVoiceMessage(_ messageAccount: String!, urgentNewMessageCount: Int32, urgentOldMessageCount: Int32, newMessageCount: Int32, oldMessageCount: Int32) {

        numpadViewController.setStatusText("Has voice messages,\(messageAccount!)(\(urgentNewMessageCount),\(urgentOldMessageCount),\(newMessageCount),\(newMessageCount))")
    }

    func onWaitingFaxMessage(_ messageAccount: String!, urgentNewMessageCount: Int32, urgentOldMessageCount: Int32, newMessageCount: Int32, oldMessageCount: Int32) {

        numpadViewController.setStatusText("Has Fax messages,\(messageAccount!)(\(urgentNewMessageCount),\(urgentOldMessageCount),\(newMessageCount),\(newMessageCount))")
    }

    func onRecvDtmfTone(_ sessionId: CLong, tone: CInt) {
        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Received DTMF tone: \(tone)  on line \(index)")
    }

    func onRecvOptions(_ optionsMessage: String!) {

        NSLog("Received an OPTIONS message:\(optionsMessage!)")
    }

    func onRecvInfo(_ infoMessage: String!) {

        NSLog("Received an INFO message:\(infoMessage!)")
    }

    func onRecvNotifyOfSubscription(_ subscribeId: Int, notifyMessage: String!, messageData: UnsafeMutablePointer<UInt8>!, messageDataLength: Int32) {
        NSLog("Received an Notify message")
    }

    // Instant Message/Presence Event

    func onPresenceRecvSubscribe(_ subscribeId: Int, fromDisplayName: String!, from: String!, subject: String!) {

        imViewController.onPresenceRecvSubscribe(subscribeId, fromDisplayName: fromDisplayName, from: from, subject: subject)
    }

    func onPresenceOnline(_ fromDisplayName: String!, from: String!, stateText: String!) {

        imViewController.onPresenceOnline(fromDisplayName!, from: from!,
                                          stateText: stateText!)
    }

    func onPresenceOffline(_ fromDisplayName: String!, from: String!) {
        
        imViewController.onPresenceOffline(fromDisplayName!, from: from!)
    }

    func onRecvMessage(_ sessionId: Int, mimeType: String!, subMimeType: String!, messageData: UnsafeMutablePointer<UInt8>!, messageDataLength: Int32){

        let index = findSession(sessionId)
        if index == -1 {
            return
        }

        numpadViewController.setStatusText("Received a MESSAGE message on line \(index)")

        if mimeType == "text", subMimeType == "plain" {
            let recvMessage = String(cString: messageData)

            showAlertView("recvMessage", message: recvMessage)
        } else if mimeType == "application", subMimeType == "vnd.3gpp.sms" {
            // The messageData is binary data
        } else if mimeType == "application", subMimeType == "vnd.3gpp2.sms" {
            // The messageData is binary data
        }
    }

    func onRecvOutOfDialogMessage(_ fromDisplayName: String!, from: String!, toDisplayName: String!, to: String!, mimeType: String!, subMimeType: String!, messageData: UnsafeMutablePointer<UInt8>!, messageDataLength: Int32, sipMessage: String!) {


        numpadViewController.setStatusText("Received a message(out of dialog) from \(from!)")

        if mimeType == "text", subMimeType == "plain" {
            let strMessageData = String(cString: messageData)

            showAlertView(from!, message: strMessageData)
        } else if mimeType == "application", subMimeType == "vnd.3gpp.sms" {
            // The messageData is binary data
        } else if mimeType == "application", subMimeType == "vnd.3gpp2.sms" {
            // The messageData is binary data
        }
    }

    
    func onSendMessageSuccess(_ sessionId: Int, messageId: Int, sipMessage: String!) {

        imViewController.onSendMessageSuccess(messageId)
    }

    
    func onSendMessageFailure(_ sessionId: Int, messageId: Int, reason: String!, code: Int32, sipMessage: String!) {

        imViewController.onSendMessageFailure(messageId, reason: reason!, code: Int(code))
    }


    func onSendOutOfDialogMessageSuccess(_ messageId: Int, fromDisplayName: String!, from: String!, toDisplayName: String!, to: String!, sipMessage: String!) {

        imViewController.onSendMessageSuccess(messageId)
    }

  


    func onSendOutOfDialogMessageFailure(_ messageId: Int, fromDisplayName: String!, from: String!, toDisplayName: String!, to: String!, reason: String!, code: Int32, sipMessage: String!) {

        imViewController.onSendMessageFailure(messageId, reason: reason!, code: Int(code))
    }

    func onSubscriptionFailure(_ subscribeId: Int, statusCode: Int32) {
        NSLog("SubscriptionFailure subscribeId \(subscribeId) statusCode: \(statusCode)")
    }

    func onSubscriptionTerminated(_ subscribeId: Int) {
        NSLog("SubscriptionFailure subscribeId \(subscribeId)")
    }

    // Play file event
    func onPlayFileFinished(_ sessionId: Int, fileName: String!) {
        NSLog("PlayFileFinished session \(sessionId)")
    }
    
    func onStatistics(_ sessionId: Int, stat: String!) {
        NSLog("onStatistics session \(sessionId)")
    }
    
    /* !!! IMPORTANT !!!

     Don't call any PortSIP SDK API functions in here directly. If you want to call the PortSIP API functions or
     other code which will spend long time, you should post a message to main thread(main window) or other thread,
     let the thread to call SDK API functions or other code.
     */
    // RTP/Audio/video stream callback data
    func onRTPPacketCallback(_ sessionId: Int, mediaType: Int32, direction: DIRECTION_MODE, rtpPacket RTPPacket: UnsafeMutablePointer<UInt8>!, packetSize: Int32) {
        /* !!! IMPORTANT !!!

         Don't call any PortSIP SDK API functions in here directly. If you want to call the PortSIP API functions or
         other code which will spend long time, you should post a message to main thread(main window) or other thread,
         let the thread to call SDK API functions or other code.
         */
    }

    func onAudioRawCallback(_: CLong,
                            audioCallbackMode _: CInt,
                            data _: UnsafeMutablePointer<UInt8>,
                            dataLength _: CInt,
                            samplingFreqHz _: CInt) {
        /* !!! IMPORTANT !!!

         Don't call any PortSIP SDK API functions in here directly. If you want to call the PortSIP API functions or
         other code which will spend long time, you should post a message to main thread(main window) or other thread,
         let the thread to call SDK API functions or other code.
         */
    }

    func onVideoRawCallback(_: Int, videoCallbackMode _: Int32, width _: Int32, height _: Int32, data _: UnsafeMutablePointer<UInt8>!, dataLength _: Int32) -> Int32 {
        /* !!! IMPORTANT !!!

         Don't call any PortSIP SDK API functions in here directly. If you want to call the PortSIP API functions or
         other code which will spend long time, you should post a message to main thread(main window) or other thread,
         let the thread to call SDK API functions or other code.
         */
        0
    }

    func findSession(_ sessionId: Int) -> Int {
        var index = -1
        for session in sessionArray {
            if sessionId == session.sessionId {
                index = sessionArray.firstIndex(where: { $0 === session })!
                break
            }
        }

        return index
    }

    func pressNumpadButton(_ dtmf: Int32) {
        if sessionArray[activeLine].sessionState {
            portSIPSDK.sendDtmf(sessionArray[activeLine].sessionId, dtmfMethod: DTMF_RFC2833, code: dtmf, dtmfDration: 160, playDtmfTone: true)
        }
    }

    func makeCall(_ callee: String, videoCall: Bool) {
        if sessionArray[activeLine].sessionState ||
            sessionArray[activeLine].recvCallState {
            showAlertView("Warning", message: "Current line is busy now, please switch a line")

            return
        }

        let sessionId = portSIPSDK.call(callee, sendSdp: true, videoCall: videoCall)

        if sessionId >= 0 {
            sessionArray[activeLine].sessionId = sessionId
            sessionArray[activeLine].sessionState = true
            sessionArray[activeLine].videoState = videoCall

            numpadViewController.setStatusText("Calling:\(callee)on line \(String(describing: activeLine))")
        } else {
            numpadViewController.setStatusText("make call failure ErrorCode =\(sessionId)")
        }
    }

    func hungUpCall() {
        if isConference != nil {
            removeFromConference(sessionArray[activeLine].sessionId)
        }

        if sessionArray[activeLine].sessionState {
            portSIPSDK.hangUp(sessionArray[activeLine].sessionId)
            if sessionArray[activeLine].videoState {
                videoViewController.onStopVideo(sessionArray[activeLine].sessionId)
            }
            sessionArray[activeLine].reset()
            numpadViewController.setStatusText("Hungup call on line \(String(describing: activeLine))")
        } else if sessionArray[activeLine].recvCallState {
            portSIPSDK.rejectCall(sessionArray[activeLine].sessionId, code: 486)
            sessionArray[activeLine].reset()

            numpadViewController.setStatusText("Rejected call on line %zd")
        }

        mSoundService.stopRingTone()
        mSoundService.stopRingBackTone()

        setLoudspeakerStatus(true)
    }

    func holdCall() {
        if !sessionArray[activeLine].sessionState ||
            sessionArray[activeLine].holdState {
            return
        }

        portSIPSDK.hold(sessionArray[activeLine].sessionId)
        sessionArray[activeLine].holdState = true

        numpadViewController.setStatusText("Hold call on line \(String(describing: activeLine))")

        if isConference != nil {
            holdAllCall()
        }
    }

    func unholdCall() {
        if !sessionArray[activeLine].sessionState ||
            !sessionArray[activeLine].holdState {
            return
        }

        portSIPSDK.unHold(sessionArray[activeLine].sessionId)
        sessionArray[activeLine].holdState = false

        numpadViewController.setStatusText("UnHold call on line \(String(describing: activeLine))")

        if isConference != nil {
            unholdAllCall()
        }
    }

    func referCall(_ referTo: String) {
        if !sessionArray[activeLine].sessionState {
            showAlertView("Warning", message: "Need to make the call established first")
            return
        }

        let ret = portSIPSDK.refer(sessionArray[activeLine].sessionId, referTo: referTo)
        if ret != 0 {
            showAlertView("Warning", message: "Refer failed")
        }
    }

    func muteCall(_ mute: Bool) {
        if sessionArray[activeLine].sessionState {
            if mute {
                portSIPSDK.muteSession(sessionArray[activeLine].sessionId,
                                       muteIncomingAudio: true,
                                       muteOutgoingAudio: true,
                                       muteIncomingVideo: true,
                                       muteOutgoingVideo: true)
                if isConference != nil {
                    muteAllCall()
                }
            } else {
                portSIPSDK.muteSession(sessionArray[activeLine].sessionId,
                                       muteIncomingAudio: false,
                                       muteOutgoingAudio: false,
                                       muteIncomingVideo: false,
                                       muteOutgoingVideo: false)
                if isConference != nil {
                    unMuteAllCall()
                }
            }
        }
    }

    func setLoudspeakerStatus(_ enable: Bool) {
        portSIPSDK.setLoudspeakerStatus(enable)
    }

    func didSelectLine(_ activedLine: Int) {
        let tabBarController = window?.rootViewController as! UITabBarController

        tabBarController.dismiss(animated: true, completion: nil)

        if !sipRegistered || activeLine == activedLine {
            return
        }

        if sessionArray[activeLine].sessionState,
            !sessionArray[activeLine].holdState,
            !isConference {
            // Need to hold this line
            portSIPSDK.hold(sessionArray[activeLine].sessionId)
            portSIPSDK.setRemoteVideoWindow(sessionArray[activeLine].sessionId, remoteVideoWindow: nil)

            sessionArray[activeLine].holdState = true

            numpadViewController.setStatusText("Hold call on line \(activedLine)")
        }

        activeLine = activedLine
        numpadViewController.buttonLine.setTitle("Line: \(activeLine!)", for: .normal)

        if sessionArray[activeLine].sessionState,
            sessionArray[activeLine].holdState,
            !isConference {
            // Need to unhold this line
            portSIPSDK.unHold(sessionArray[activeLine].sessionId)
            portSIPSDK.setRemoteVideoWindow(sessionArray[activeLine].sessionId, remoteVideoWindow: videoViewController.viewRemoteVideo)

            sessionArray[activeLine].holdState = false

            numpadViewController.setStatusText("unHold call on line \(activeLine!)")
        }
    }

    func switchSessionLine() {
        let storyBoard = UIStoryboard(name: "Main", bundle: nil)

        let selectLineView = storyBoard.instantiateViewController(withIdentifier: "LineTableViewController") as! LineTableViewController

        selectLineView.delegate = self
        selectLineView.activeLine = activeLine

        let tabBarController = window?.rootViewController as! UITabBarController

        tabBarController.present(selectLineView, animated: true, completion: nil)
    }

    @discardableResult
    func createConference(_ conferenceVideoWindow: PortSIPVideoRenderView) -> Bool {
        if !isConference {
            let ret = portSIPSDK.createVideoConference(conferenceVideoWindow, videoWidth: 352, videoHeight: 288, layout: 0)
            if ret != 0 {
                NSLog("Create Conference fail")
                isConference = false
                return false
            }

            isConference = true
            conferenceId = ret

            for session in sessionArray {
                if session.sessionState {
                    if session.holdState {
                        portSIPSDK.unHold(session.sessionId)
                        session.holdState = false
                    }
                    joinToConference(session.sessionId)
                }
            }
        }

        return true
    }

    @discardableResult
    func joinToConference(_ sessionId: Int) -> Bool {
        if isConference != nil {
            let ret = portSIPSDK.join(toConference: sessionId)
            if ret != 0 {
                NSLog("Join to Conference fail")
                return false
            } else {
                // Remove session remote video window, Only show conference video windows
                portSIPSDK.setRemoteVideoWindow(sessionId, remoteVideoWindow: nil)
                portSIPSDK.sendVideo(sessionId, sendState: true)
                NSLog("Join to Conference success")
                return true
            }
        }
        return false
    }

    func removeFromConference(_ sessionId: Int) {
        if isConference != nil {
            let ret = portSIPSDK.remove(fromConference: sessionId)
            if ret != 0 {
                NSLog("Session %zd Remove from Conference fail", sessionId)
            } else {
                NSLog("Session %zd Remove from Conference success", sessionId)
            }
        }
    }

    func destoryConference(_: UIView) {
        if isConference != nil {
            for session in sessionArray {
                if session.sessionState {
                    portSIPSDK.remove(fromConference: session.sessionId)
                    if sessionArray.firstIndex(where: { $0 === session }) != activeLine {
//                    if (sessionArray.indexOf(session) != activeLine) {
                        if !session.holdState {
                            portSIPSDK.hold(session.sessionId)
                            session.holdState = true
                        }
                    }
                }
            }

            portSIPSDK.destroyConference()
            isConference = false
            NSLog("DestoryConference")
        }
    }

    func holdAllCall() {
        for session in sessionArray {
            if session.sessionState {
                portSIPSDK.hold(session.sessionId)
                session.holdState = true
            }
        }
        NSLog("holdAllCall...")
    }

    func unholdAllCall() {
        for session in sessionArray {
            if session.sessionState {
                portSIPSDK.unHold(session.sessionId)
                session.holdState = false
            }
        }
        NSLog("unholdAllCall...")
    }

    func muteAllCall() {
        for session in sessionArray {
            if session.sessionState {
                portSIPSDK.muteSession(session.sessionId,
                                       muteIncomingAudio: true,
                                       muteOutgoingAudio: true,
                                       muteIncomingVideo: true,
                                       muteOutgoingVideo: true)
            }
        }
    }

    func unMuteAllCall() {
        for session in sessionArray {
            if session.sessionState {
                portSIPSDK.muteSession(session.sessionId,
                                       muteIncomingAudio: false,
                                       muteOutgoingAudio: false,
                                       muteIncomingVideo: false,
                                       muteOutgoingVideo: false)
            }
        }
    }

    
    func showAlertView(_ title: String?, message: String?) {
        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)

        let ok = UIAlertAction(title: "OK", style: .default, handler: nil)
        alertController.addAction(ok)

        let tabBarController = window?.rootViewController as! UITabBarController

        tabBarController.present(alertController, animated: true)
    }
    
    func processCall(accept:Bool,video:Bool,index:Int) {
        mSoundService.stopRingTone()

   
        if (!accept){ // reject Call
            portSIPSDK.rejectCall(sessionArray[index].sessionId, code: 486)

            numpadViewController.setStatusText("Reject Call on line \(index)")
        } else if (accept && !video) { // Answer Call
            let nRet = portSIPSDK.answerCall(sessionArray[index].sessionId, videoCall: false)
            if nRet == 0 {
                sessionArray[index].sessionState = true
                sessionArray[index].videoState = false

                numpadViewController.setStatusText("Answer Call on line \(index)")
                didSelectLine(index)

                if isConference != nil, isConference {
                    joinToConference(sessionArray[index].sessionId)
                }
            } else {
                sessionArray[index].reset()

                numpadViewController.setStatusText("Answer Call on line \(index) Failed")
            }
        } else if(accept && video){ // Answer Video Call
            let nRet = portSIPSDK.answerCall(sessionArray[index].sessionId, videoCall: true)
            if nRet == 0 {
                sessionArray[index].sessionState = true
                sessionArray[index].videoState = true
                videoViewController.onStartVideo(sessionArray[index].sessionId)

                numpadViewController.setStatusText("Answer Call on line \(index)")
                didSelectLine(index)

                if isConference != nil, isConference {
                    joinToConference(sessionArray[index].sessionId)
                }
            } else {
                sessionArray[index].reset()

                numpadViewController.setStatusText("Answer Call on line \(index) Failed")
            }
        }
    }
}
