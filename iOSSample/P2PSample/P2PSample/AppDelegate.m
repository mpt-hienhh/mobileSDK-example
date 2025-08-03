//
//  AppDelegate.m
//  SIPSample
//
//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//

#import "AppDelegate.h"
#import "Reachability.h"
#import "SoundService.h"
#import <UserNotifications/UserNotifications.h>

@interface AppDelegate () {
  SoundService *_mSoundService;
  Reachability *internetReach;
}
- (int)findSession:(long)sessionId;
@end

@implementation AppDelegate

- (int)findSession:(long)sessionId {
  int index = -1;
  for (int i = LINE_BASE; i < MAX_LINES; ++i) {
    if (sessionId == sessionArray[i].sessionId) {
      index = i;
      break;
    }
  }

  return index;
}

- (void)pressNumpadButton:(char)dtmf {
  if (sessionArray[_activeLine].sessionState) {
    [portSIPSDK sendDtmf:sessionArray[_activeLine].sessionId
              dtmfMethod:DTMF_RFC2833
                    code:dtmf
             dtmfDration:160
            playDtmfTone:YES];
  }
}

- (void)makeCall:(NSString *)callee videoCall:(BOOL)videoCall {
  if (sessionArray[_activeLine].sessionState ||
      sessionArray[_activeLine].recvCallState) {
    [self showAlertView:@"Warning" message:@"Current line is busy now, please switch a line"];

    return;
  }

  long sessionId = [portSIPSDK call:callee sendSdp:YES videoCall:videoCall];

  if (sessionId >= 0) {
    sessionArray[_activeLine].sessionId = sessionId;
    sessionArray[_activeLine].sessionState = YES;
    sessionArray[_activeLine].videoState = videoCall;

    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"Calling:%@ on line %zd",
                                                 callee, _activeLine]];
  } else {
    [numpadViewController
        setStatusText:[NSString
                          stringWithFormat:@"make call failure ErrorCode =%zd",
                                           sessionId]];
  }
}

- (void)hungUpCall {

  if (_isConference) {
    [self removeFromConference:sessionArray[_activeLine].sessionId];
  }

  if (sessionArray[_activeLine].sessionState) {
    [portSIPSDK hangUp:sessionArray[_activeLine].sessionId];
    if (sessionArray[_activeLine].videoState) {
      [videoViewController onStopVideo:sessionArray[_activeLine].sessionId];
    }
    [sessionArray[_activeLine] reset];
    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"Hungup call on line %zd",
                                                 _activeLine]];

  } else if (sessionArray[_activeLine].recvCallState) {
    [portSIPSDK rejectCall:sessionArray[_activeLine].sessionId code:486];
    [sessionArray[_activeLine] reset];

    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"Rejected call on line %zd",
                                                 _activeLine]];
  }

  [_mSoundService stopRingTone];
  [_mSoundService stopRingBackTone];

  [self setLoudspeakerStatus:YES];
}

- (void)holdCall {
  if (!sessionArray[_activeLine].sessionState ||
      sessionArray[_activeLine].holdState) {
    return;
  }

  [portSIPSDK hold:sessionArray[_activeLine].sessionId];
  sessionArray[_activeLine].holdState = YES;

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Hold the call on line %zd",
                                               (long)_activeLine]];

  if (_isConference) {
    [self holdAllCall];
  }
}

- (void)unholdCall {
  if (!sessionArray[_activeLine].sessionState ||
      !sessionArray[_activeLine].holdState) {
    return;
  }

  [portSIPSDK unHold:sessionArray[_activeLine].sessionId];
  sessionArray[_activeLine].holdState = NO;

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"UnHold the call on line %zd",
                                               (long)_activeLine]];

  if (_isConference) {
    [self unholdAllCall];
  }
}

- (void)referCall:(NSString *)referTo {
  if (!sessionArray[_activeLine].sessionState) {
    [self showAlertView:@"Warning" message:@"Need to make the call established first"];
    return;
  }

  int errorCodec =
      [portSIPSDK refer:sessionArray[_activeLine].sessionId referTo:referTo];
  if (errorCodec != 0) {
    [self showAlertView:@"Warning" message:@"Refer failed"];
  }
}

- (void)muteCall:(BOOL)mute {
  if (sessionArray[_activeLine].sessionState) {
    if (mute) {
      [portSIPSDK muteSession:sessionArray[_activeLine].sessionId
            muteIncomingAudio:YES
            muteOutgoingAudio:YES
            muteIncomingVideo:YES
            muteOutgoingVideo:YES];
      if (_isConference) {
        [self muteAllCall];
      }
    } else {
      [portSIPSDK muteSession:sessionArray[_activeLine].sessionId
            muteIncomingAudio:NO
            muteOutgoingAudio:NO
            muteIncomingVideo:NO
            muteOutgoingVideo:NO];
      if (_isConference) {
        [self unMuteAllCall];
      }
    }
  }
}

- (void)setLoudspeakerStatus:(BOOL)enable {
  [portSIPSDK setLoudspeakerStatus:enable];
}

- (void)didSelectLine:(NSInteger)activeLine {
  UITabBarController *tabBarController =
      (UITabBarController *)self.window.rootViewController;

  [tabBarController dismissViewControllerAnimated:YES completion:nil];

  if (!sipRegistered || _activeLine == activeLine) {
    return;
  }

  if (sessionArray[_activeLine].sessionState &&
      !sessionArray[_activeLine].holdState && !_isConference) {
    // Need to hold this line
    [portSIPSDK hold:sessionArray[_activeLine].sessionId];
    [portSIPSDK setRemoteVideoWindow:sessionArray[_activeLine].sessionId
                   remoteVideoWindow:nil];

    sessionArray[_activeLine].holdState = YES;

    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"Hold call on line %zd",
                                                 _activeLine]];
  }

  _activeLine = activeLine;
  [numpadViewController.buttonLine
      setTitle:[NSString stringWithFormat:@"Line%zd:", _activeLine]
      forState:UIControlStateNormal];

  if (sessionArray[_activeLine].sessionState &&
      sessionArray[_activeLine].holdState && !_isConference) {
    // Need to unhold this line
    [portSIPSDK unHold:sessionArray[_activeLine].sessionId];
    [portSIPSDK setRemoteVideoWindow:sessionArray[_activeLine].sessionId
                   remoteVideoWindow:videoViewController.viewRemoteVideo];

    sessionArray[_activeLine].holdState = NO;

    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"unHold call on line %zd",
                                                 _activeLine]];
  }
}

- (void)switchSessionLine {
  UIStoryboard *stryBoard =
      [UIStoryboard storyboardWithName:@"Main" bundle:nil];

  LineTableViewController *selectLineView = [stryBoard
      instantiateViewControllerWithIdentifier:@"LineTableViewController"];

  selectLineView.delegate = self;
  selectLineView.activeLine = _activeLine;

  UITabBarController *tabBarController =
      (UITabBarController *)self.window.rootViewController;

  [tabBarController presentViewController:selectLineView
                                 animated:YES
                               completion:nil];
}

-(void)postNotification:(NSString*)title body:(NSString*)body sound:(UNNotificationSound*)sound triger:(nullable UNNotificationTrigger *)trigger{
    UNMutableNotificationContent * notification = [[UNMutableNotificationContent alloc] init];
    
    notification.title = title;
    notification.body = body;
    notification.sound = sound;
    NSString *identifier = [[NSUUID new] UUIDString];
    UNNotificationRequest *notificationRequest= [UNNotificationRequest requestWithIdentifier:identifier content:notification trigger:trigger];
    [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:notificationRequest withCompletionHandler:^(NSError * _Nullable error) {
        NSLog(@"%@",error);
    }];
}

//
//	sip callback events implementation
//
// Register Event
- (void)onRegisterSuccess:(NSString*) statusText
               statusCode:(int)statusCode
               sipMessage:(NSString*)sipMessage

{
  sipRegistered = YES;
  [loginViewController onRegisterSuccess:statusCode withStatusText:statusText];
};

- (void)onRegisterFailure:(NSString*)statusText
               statusCode:(int)statusCode
               sipMessage:(NSString*)sipMessage {
  sipRegistered = NO;
  [loginViewController onRegisterFailure:statusCode withStatusText:statusText];
};

// Call Event
- (void)onInviteIncoming:(long)sessionId
       callerDisplayName:(NSString*)callerDisplayName
                  caller:(NSString*)caller
       calleeDisplayName:(NSString*)calleeDisplayName
                  callee:(NSString*)callee
             audioCodecs:(NSString*)audioCodecs
             videoCodecs:(NSString*)videoCodecs
             existsAudio:(BOOL)existsAudio
             existsVideo:(BOOL)existsVideo
              sipMessage:(NSString*)sipMessage {
  int index = -1;
  for (int i = 0; i < MAX_LINES; ++i) {
    if (!sessionArray[i].sessionState && !sessionArray[i].recvCallState) {
      sessionArray[i].recvCallState = YES;
      index = i;
      break;
    }
  }

  if (index == -1) {
    [portSIPSDK rejectCall:sessionId code:486];
    return;
  }

  sessionArray[index].sessionId = sessionId;
  sessionArray[index].videoState = existsVideo;
  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Incoming call:%@ on line %d",
                                               caller, index]];

  [_mSoundService playRingTone];

  if ([UIApplication sharedApplication].applicationState ==
      UIApplicationStateBackground) {
      [self postNotification:@"PIPSample"
                        body:[NSString stringWithFormat:@"%@ \n<%@>%@",
                                       existsVideo?NSLocalizedString(@"Video call from",@"Video call from"):NSLocalizedString(@"Call from", @"Call from"),callerDisplayName, caller]
                       sound:NULL
                      triger:nil];
  }

  UIAlertController *alertView;
  if (existsVideo) { // video call
      alertView = [UIAlertController alertControllerWithTitle:@"Incoming Call" message:[NSString
      stringWithFormat:@"Call from <%@>%@ on line %d",callerDisplayName, caller, index]
      preferredStyle:UIAlertControllerStyleAlert];
      
      [alertView addAction:[UIAlertAction actionWithTitle:@"Reject" style:UIAlertActionStyleDefault
         handler:^(UIAlertAction *action) {
         [self processCall:NO videoCall:YES callIndex:index];
      }]];
      [alertView addAction:[UIAlertAction actionWithTitle:@"Audio" style:UIAlertActionStyleDefault
         handler:^(UIAlertAction *action) {
        [self processCall:YES videoCall:NO callIndex:index];
      }]];
      [alertView addAction:[UIAlertAction actionWithTitle:@"Video" style:UIAlertActionStyleDefault
         handler:^(UIAlertAction *action) {
        [self processCall:YES videoCall:YES callIndex:index];
      }]];
      
      

  } else {
      alertView = [UIAlertController alertControllerWithTitle:@"Incoming Call" message:[NSString
      stringWithFormat:@"Call from <%@>%@ on line %d",callerDisplayName, caller, index]
      preferredStyle:UIAlertControllerStyleAlert];
      
      [alertView addAction:[UIAlertAction actionWithTitle:@"Reject" style:UIAlertActionStyleDefault
         handler:^(UIAlertAction *action) {
          [self processCall:NO videoCall:NO callIndex:index];
      }]];
      
      [alertView addAction:[UIAlertAction actionWithTitle:@"Accept" style:UIAlertActionStyleDefault
         handler:^(UIAlertAction *action) {
          [self processCall:YES videoCall:NO callIndex:index];
      }]];
  }
    
  [self.window.rootViewController presentViewController:alertView animated:YES completion:nil];
};

- (void)onInviteTrying:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Call is trying on line %d", index]];
};

- (void)onInviteSessionProgress:(long)sessionId
                    audioCodecs:(NSString*)audioCodecs
                    videoCodecs:(NSString*)videoCodecs
               existsEarlyMedia:(BOOL)existsEarlyMedia
                    existsAudio:(BOOL)existsAudio
                    existsVideo:(BOOL)existsVideo
                     sipMessage:(NSString*)sipMessage {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  if (existsEarlyMedia) {
    // Checking does this call has video
    if (existsVideo) {
      // This incoming call has video
      // If more than one codecs using, then they are separated with "#",
      // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by
      // yourself.
    }

    if (existsAudio) {
      // If more than one codecs using, then they are separated with "#",
      // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by
      // yourself.
    }
  }

  sessionArray[index].existEarlyMedia = existsEarlyMedia;

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Call session progress on line %d",
                                         index]];
}

- (void)onInviteRinging:(long)sessionId
             statusText:(NSString*)statusText
             statusCode:(int)statusCode
             sipMessage:(NSString*)sipMessage {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  if (!sessionArray[index].existEarlyMedia) {
    // No early media, you must play the local WAVE file for ringing tone
    [_mSoundService playRingBackTone];
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Call ringing on line %d", index]];
}

- (void)onInviteAnswered:(long)sessionId
       callerDisplayName:(NSString*)callerDisplayName
                  caller:(NSString*)caller
       calleeDisplayName:(NSString*)calleeDisplayName
                  callee:(NSString*)callee
             audioCodecs:(NSString*)audioCodecs
             videoCodecs:(NSString*)videoCodecs
             existsAudio:(BOOL)existsAudio
             existsVideo:(BOOL)existsVideo
              sipMessage:(NSString*)sipMessage  {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  // If more than one codecs using, then they are separated with "#",
  // for example: "g.729#GSM#AMR", "H264#H263", you have to parse them by
  // yourself.
  // Checking does this call has video
  if (existsVideo) {
    [videoViewController onStartVideo:sessionId];
  }

  if (existsAudio) {
  }

  sessionArray[index].sessionState = YES;
  sessionArray[_activeLine].videoState = existsVideo;

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Call Established on line  %d",
                                               index]];

  // If this is the refer call then need set it to normal
  if (sessionArray[index].isReferCall) {

    sessionArray[index].isReferCall = NO;
    sessionArray[index].originCallSessionId = -1;
  }

  /// todo: joinConference(index);
  if (_isConference) {
    [self joinToConference:sessionId];
  }
  [_mSoundService stopRingBackTone];
}

- (void)onInviteFailure:(long)sessionId
      callerDisplayName:(NSString*)callerDisplayName
                 caller:(NSString*)caller
      calleeDisplayName:(NSString*)calleeDisplayName
                 callee:(NSString*)callee
                 reason:(NSString*)reason
                   code:(int)code
             sipMessage:(NSString*)sipMessage{
    if(sessionId==INVALID_SESSION_ID){
        NSLog(@"This is an invalidate session from %@.reason=%@", caller,reason);
        return;
    }
    int index = [self findSession:sessionId];
    if (index == -1) {
        return;
    }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Failed to call on line  %d,%@(%d)",
                                         index, reason, code]];

  if (sessionArray[index].isReferCall) {
    // Take off the origin call from HOLD if the refer call is failure
    long originIndex = -1;
    for (int i = LINE_BASE; i < MAX_LINES; ++i) {
      // Looking for the origin call
      if (sessionArray[i].sessionId ==
          sessionArray[index].originCallSessionId) {
        originIndex = i;
        break;
      }
    }

    if (originIndex != -1) {
      [numpadViewController
          setStatusText:[NSString
                            stringWithFormat:@"Call failure on line  %d,%@(%d)",
                                             index, reason, code]];

      // Now take off the origin call
      [portSIPSDK unHold:sessionArray[index].originCallSessionId];

      sessionArray[originIndex].holdState = NO;

      // Switch the currently line to origin call line
      _activeLine = originIndex;

      NSLog(@"Current line is: %zd", _activeLine);
    }
  }

  [sessionArray[index] reset];

  [_mSoundService stopRingTone];
  [_mSoundService stopRingBackTone];
  [self setLoudspeakerStatus:YES];
}

- (void)onInviteUpdated:(long)sessionId
            audioCodecs:(NSString*)audioCodecs
            videoCodecs:(NSString*)videoCodecs
           screenCodecs:(NSString*)screenCodecs
            existsAudio:(BOOL)existsAudio
            existsVideo:(BOOL)existsVideo
           existsScreen:(BOOL)existsScreen
             sipMessage:(NSString*)sipMessage {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  // Checking does this call has video
  if (existsVideo) {
    [videoViewController onStartVideo:sessionId];
  }
  if (existsAudio) {
  }

  [numpadViewController
      setStatusText:
          [NSString
              stringWithFormat:@"The call has been updated on line %d", index]];
}

- (void)onInviteConnected:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"The call is connected on line %d",
                                         index]];
  if (sessionArray[index].videoState) {
    [self setLoudspeakerStatus:YES];
  } else {
    [self setLoudspeakerStatus:NO];
  }
  NSLog(@"onInviteConnected...");
}

- (void)onInviteBeginingForward:(NSString*)forwardTo {
  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Call has been forward to:%@",
                                               forwardTo]];
}

- (void)onInviteClosed:(long)sessionId
            sipMessage:(NSString*)sipMessage {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Call closed by remote on line %d",
                                         index]];

  if (sessionArray[index].videoState) {
    [videoViewController onStopVideo:sessionId];
  }

  [sessionArray[index] reset];

  [_mSoundService stopRingTone];
  [_mSoundService stopRingBackTone];
  // Setting speakers for sound output (The system default behavior)
  [self setLoudspeakerStatus:YES];
  NSLog(@"onInviteClosed...");
}

- (void)onDialogStateUpdated:(NSString*)BLFMonitoredUri
              BLFDialogState:(NSString*)BLFDialogState
                 BLFDialogId:(NSString*)BLFDialogId
          BLFDialogDirection:(NSString*)BLFDialogDirection {
  NSLog(
      @"The user %@ dialog state is updated:%@, dialog id: %@, direction: %@ ",
      BLFMonitoredUri, BLFDialogState, BLFDialogId, BLFDialogDirection);
}

- (void)onRemoteHold:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Placed on hold by remote on line %d",
                                         index]];
}

- (void)onRemoteUnHold:(long)sessionId
           audioCodecs:(NSString*)audioCodecs
           videoCodecs:(NSString*)videoCodecs
           existsAudio:(BOOL)existsAudio
           existsVideo:(BOOL)existsVideo {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Take off hold by remote on line  %d",
                                         index]];
}

// Transfer Event
- (void)onReceivedRefer:(long)sessionId
                referId:(long)referId
                     to:(NSString*)to
                   from:(NSString*)from
        referSipMessage:(NSString*)referSipMessage {
  int index = [self findSession:sessionId];
  if (index == -1) { // Not found the refer session, reject refer.
    [portSIPSDK rejectRefer:referId];
    return;
  }

  [numpadViewController
      setStatusText:[NSString stringWithFormat:
                                  @"Received the refer on line %d, refer to %@",
                                  index, to]];

  // auto accept refer
  long referSessionId =
      [portSIPSDK acceptRefer:referId
               referSignaling:referSipMessage];
  if (referSessionId <= 0) {
    [numpadViewController
        setStatusText:[NSString
                          stringWithFormat:@"Failed to accept the refer."]];
  } else {
    [portSIPSDK hangUp:sessionArray[index].sessionId];
    [sessionArray[index] reset];

    sessionArray[index].sessionId = referSessionId;
    sessionArray[index].sessionState = YES;
    sessionArray[index].isReferCall = YES;
    sessionArray[index].originCallSessionId = sessionArray[index].sessionId;

    [numpadViewController
        setStatusText:[NSString stringWithFormat:@"Accepted the refer, new "
                                                 @"call is trying on line %d",
                                                 index]];
  }

  /*if you want to reject Refer
   [mPortSIPSDK rejectRefer:referId];
   [numpadViewController setStatusText:@"Rejected the the refer."];
   */
}

- (void)onReferAccepted:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Line %d, the REFER was accepted.",
                                         index]];
}

- (void)onReferRejected:(long)sessionId reason:(NSString*)reason code:(int)code {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Line %d, the REFER was rejected.",
                                         index]];
}

- (void)onTransferTrying:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Transfer trying on line %d", index]];
}

- (void)onTransferRinging:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Transfer ringing on line %d",
                                               index]];
}

- (void)onACTVTransferSuccess:(long)sessionId {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Transfer succeeded on line %d",
                                               index]];

  // Transfer has success, hangup call.
  [portSIPSDK hangUp:sessionId];
}

- (void)onACTVTransferFailure:(long)sessionId
                       reason:(NSString*)reason
                         code:(int)code {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString stringWithFormat:@"Failed to transfer on line %d",
                                               index]];
}

// Signaling Event
- (void)onReceivedSignaling:(long)sessionId message:(NSString*)message {
  // This event will be fired when the SDK received a SIP message
  // you can use signaling to access the SIP message.
}

- (void)onSendingSignaling:(long)sessionId message:(NSString*)message {
  // This event will be fired when the SDK sent a SIP message
  // you can use signaling to access the SIP message.
}

- (void)onWaitingVoiceMessage:(NSString*)messageAccount
        urgentNewMessageCount:(int)urgentNewMessageCount
        urgentOldMessageCount:(int)urgentOldMessageCount
              newMessageCount:(int)newMessageCount
              oldMessageCount:(int)oldMessageCount {
  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Has voice messages,%@(%d,%d,%d,%d)",
                                         messageAccount, urgentNewMessageCount,
                                         urgentOldMessageCount, newMessageCount,
                                         oldMessageCount]];
}

- (void)onWaitingFaxMessage:(NSString*)messageAccount
      urgentNewMessageCount:(int)urgentNewMessageCount
      urgentOldMessageCount:(int)urgentOldMessageCount
            newMessageCount:(int)newMessageCount
            oldMessageCount:(int)oldMessageCount {
  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Has Fax messages,%@(%d,%d,%d,%d)",
                                         messageAccount, urgentNewMessageCount,
                                         urgentOldMessageCount, newMessageCount,
                                         oldMessageCount]];
}

- (void)onRecvDtmfTone:(long)sessionId tone:(int)tone {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:[NSString
                        stringWithFormat:@"Received DTMF tone: %d  on line %d",
                                         tone, index]];
}

- (void)onRecvOptions:(NSString*)optionsMessage {
  NSLog(@"Received an OPTIONS message:%@", optionsMessage);
}

- (void)onRecvInfo:(NSString*)infoMessage {
  NSLog(@"Received an INFO message:%@", infoMessage);
}

- (void)onRecvNotifyOfSubscription:(long)subscribeId
                     notifyMessage:(NSString*)notifyMessage
                       messageData:(unsigned char *)messageData
                 messageDataLength:(int)messageDataLength {
  NSLog(@"Received an Notify message");
}

// Instant Message/Presence Event
- (void)onPresenceRecvSubscribe:(long)subscribeId
                fromDisplayName:(NSString*)fromDisplayName
                           from:(NSString*)from
                        subject:(NSString*)subject {
  [imViewController onPresenceRecvSubscribe:subscribeId
                            fromDisplayName:fromDisplayName
                                       from:from
                                    subject:subject];
}

- (void)onPresenceOnline:(NSString*)fromDisplayName
                    from:(NSString*)from
               stateText:(NSString*)stateText {
  [imViewController onPresenceOnline:fromDisplayName
                                from:from
                           stateText:stateText];
}

- (void)onPresenceOffline:(NSString*)fromDisplayName from:(NSString*)from {
  [imViewController onPresenceOffline:fromDisplayName from:from];
}

- (void)onRecvMessage:(long)sessionId
             mimeType:(NSString*)mimeType
          subMimeType:(NSString*)subMimeType
          messageData:(unsigned char *)messageData
    messageDataLength:(int)messageDataLength {
  int index = [self findSession:sessionId];
  if (index == -1) {
    return;
  }

  [numpadViewController
      setStatusText:
          [NSString stringWithFormat:@"Received a MESSAGE message on line %d",
                                     index]];

    if ([mimeType isEqualToString:@"text"]&&
        [subMimeType isEqualToString:@"plain"]) {
    NSString *recvMessage =
        [NSString stringWithUTF8String:(const char *)messageData];
    [self showAlertView:@"recvMessage" message:recvMessage];
  } else if ([mimeType isEqualToString:@"application"]&&
             [subMimeType isEqualToString:@"vnd.3gpp.sms"]) {
    // The messageData is binary data
  } else if ([mimeType isEqualToString:@"application"]&&
             [subMimeType isEqualToString:@"vnd.3gpp2.sms"]) {
    // The messageData is binary data
  }
}

- (void)onRecvOutOfDialogMessage:(NSString*)fromDisplayName
                            from:(NSString*)from
                   toDisplayName:(NSString*)toDisplayName
                              to:(NSString*)to
                        mimeType:(NSString*)mimeType
                     subMimeType:(NSString*)subMimeType
                     messageData:(unsigned char *)messageData
               messageDataLength:(int)messageDataLength
                      sipMessage:(NSString*)sipMessage {
  [numpadViewController
      setStatusText:[NSString stringWithFormat:
                                  @"Received a message(out of dialog) from %@",
                                  from]];

    if ([mimeType isEqualToString:@"text"]&&
        [subMimeType isEqualToString:@"plain"]) {
    NSString *recvMessage =
        [NSString stringWithUTF8String:(const char *)messageData];
    [self showAlertView:from message:recvMessage];
  } else if ([mimeType isEqualToString:@"application"]&&
             [subMimeType isEqualToString:@"vnd.3gpp.sms"]) {
    // The messageData is binary data
  } else if ([mimeType isEqualToString:@"application"]&&
             [subMimeType isEqualToString:@"vnd.3gpp2.sms"]) {
    // The messageData is binary data
  }
}

- (void)onSendMessageSuccess:(long)sessionId messageId:(long)messageId sipMessage:(NSString*)sipMessage{
  [imViewController onSendMessageSuccess:messageId];
}

- (void)onSendMessageFailure:(long)sessionId
                   messageId:(long)messageId
                      reason:(NSString*)reason
                        code:(int)code
                  sipMessage:(NSString*)sipMessage{
  [imViewController onSendMessageFailure:messageId reason:reason code:code];
}

- (void)onSendOutOfDialogMessageSuccess:(long)messageId
                        fromDisplayName:(NSString*)fromDisplayName
                                   from:(NSString*)from
                          toDisplayName:(NSString*)toDisplayName
                                     to:(NSString*)to
                             sipMessage:(NSString*)sipMessage{
  [imViewController onSendMessageSuccess:messageId];
}

- (void)onSendOutOfDialogMessageFailure:(long)messageId
                        fromDisplayName:(NSString*)fromDisplayName
                                   from:(NSString*)from
                          toDisplayName:(NSString*)toDisplayName
                                     to:(NSString*)to
                                 reason:(NSString*)reason
                                   code:(int)code
                             sipMessage:(NSString*)sipMessage{
  [imViewController onSendMessageFailure:messageId reason:reason code:code];
}

- (void)onSubscriptionFailure:(long)subscribeId statusCode:(int)statusCode {
  NSLog(@"SubscriptionFailure subscribeId=%ld statusCode:%d", subscribeId,
        statusCode);
}

- (void)onSubscriptionTerminated:(long)subscribeId {
  NSLog(@"onSubscriptionTerminated subscribeId=%ld", subscribeId);
}

// Play file event
- (void)onPlayAudioFileFinished:(long)sessionId fileName:(NSString*)fileName {
}

- (void)onPlayVideoFileFinished:(long)sessionId {
}

// RTP/Audio/video stream callback data

- (void)onRTPPacketCallback:(long)sessionId mediaType:(int)mediaType direction:(DIRECTION_MODE)direction RTPPacket:(unsigned char *)RTPPacket packetSize:(int)packetSize {
    /* !!! IMPORTANT !!!

     Don't call any PortSIP SDK API functions in here directly. If you want to
     call the PortSIP API functions or
     other code which will spend long time, you should post a message to main
     thread(main window) or other thread,
     let the thread to call SDK API functions or other code.
     */
}

- (void)onAudioRawCallback:(long)sessionId
         audioCallbackMode:(int)audioCallbackMode
                      data:(unsigned char *)data
                dataLength:(int)dataLength
            samplingFreqHz:(int)samplingFreqHz {
  /* !!! IMPORTANT !!!

   Don't call any PortSIP SDK API functions in here directly. If you want to
   call the PortSIP API functions or
   other code which will spend long time, you should post a message to main
   thread(main window) or other thread,
   let the thread to call SDK API functions or other code.
   */
}

- (int)onVideoRawCallback:(long)sessionId
        videoCallbackMode:(int)videoCallbackMode
                    width:(int)width
                   height:(int)height
                     data:(unsigned char *)data
               dataLength:(int)dataLength {
  /* !!! IMPORTANT !!!

   Don't call any PortSIP SDK API functions in here directly. If you want to
   call the PortSIP API functions or
   other code which will spend long time, you should post a message to main
   thread(main window) or other thread,
   let the thread to call SDK API functions or other code.
   */
  return 0;
}

- (void)onPlayFileFinished:(long)sessionId fileName:(NSString *)fileName { 
    
}


- (void)onStatistics:(long)sessionId stat:(NSString *)stat { 
    
}



- (void)processCall:(BOOL)accept videoCall:(BOOL)video callIndex:(int)index{
  [_mSoundService stopRingTone];

  if (!accept) { // reject Call
    [portSIPSDK rejectCall:sessionArray[index].sessionId code:486];

    [numpadViewController
        setStatusText:[NSString
                          stringWithFormat:@"Reject Call on line %d", index]];
  } else if (accept&&!video) { // Answer Call
    int nRet =
        [portSIPSDK answerCall:sessionArray[index].sessionId videoCall:NO];
    if (nRet == 0) {
      sessionArray[index].sessionState = YES;
      sessionArray[index].videoState = NO;

      [numpadViewController
          setStatusText:[NSString stringWithFormat:@"Answer Call on line %d",
                                                   index]];
      [self didSelectLine:index];

      if (_isConference) {
        [self joinToConference:sessionArray[index].sessionId];
      }
    } else {
      [sessionArray[index] reset];
      [numpadViewController
          setStatusText:[NSString
                            stringWithFormat:@"Answer Call on line %d Failed",
                                             index]];
    }
  } else if (accept&&video) { // Answer Video Call
    int nRet =
        [portSIPSDK answerCall:sessionArray[index].sessionId videoCall:YES];
    if (nRet == 0) {
      sessionArray[index].sessionState = YES;
      sessionArray[index].videoState = YES;
      [videoViewController onStartVideo:sessionArray[index].sessionId];

      [numpadViewController
          setStatusText:[NSString stringWithFormat:@"Answer Call on line %d",
                                                   index]];
      [self didSelectLine:index];

      if (_isConference) {
        [self joinToConference:sessionArray[index].sessionId];
      }
    } else {
      [sessionArray[index] reset];
      [numpadViewController
          setStatusText:[NSString
                            stringWithFormat:@"Answer Call on line %d Failed",
                                             index]];
    }
  }
}
- (void)showAlertView:(NSString*)title message:(NSString*)message
{
     UIAlertController *alertController = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];

    UIAlertAction* ok = [UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil];
    [alertController addAction:ok];

    [self.window.rootViewController presentViewController:alertController animated:YES completion:nil];
}

#pragma mark - Network Status
- (void)reachabilityChanged:(NSNotification *)note {
  Reachability *curReach = [note object];
  NSParameterAssert([curReach isKindOfClass:[Reachability class]]);

  NetworkStatus netStatus = [internetReach currentReachabilityStatus];

  switch (netStatus) {
  case NotReachable:
    NSLog(@"reachabilityChanged:kNotReachable");
    break;
  case ReachableViaWWAN:
    [loginViewController onOfflineButtonClick:nil];
    [loginViewController onOnlineButtonClick:nil];
    NSLog(@"reachabilityChanged:kReachableViaWWAN");
    break;
  case ReachableViaWiFi:
    [loginViewController onOfflineButtonClick:nil];
    [loginViewController onOnlineButtonClick:nil];
    NSLog(@"reachabilityChanged:kReachableViaWiFi");
    break;
  default:
    break;
  }
}

- (void)startNotifierNetwork {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(reachabilityChanged:)
             name:kReachabilityChangedNotification
           object:nil];

  [internetReach startNotifier];
}

- (void)stopNotifierNetwork {
  [internetReach stopNotifier];

  [[NSNotificationCenter defaultCenter]
      removeObserver:self
                name:kReachabilityChangedNotification
              object:nil];
}

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
  // Override point for customization after application launch.
  _mSoundService = [[SoundService alloc] init];

  portSIPSDK = [[PortSIPSDK alloc] init];
  portSIPSDK.delegate = self;

  for (int i = LINE_BASE; i < MAX_LINES; ++i) {
    sessionArray[i] = [[Session alloc] init];
  }

  _activeLine = 0;
  sipRegistered = NO;

  _isConference = NO;

    

  UITabBarController *tabBarController =
      (UITabBarController *)self.window.rootViewController;

  loginViewController = [[tabBarController viewControllers] objectAtIndex:0];
  numpadViewController = [[tabBarController viewControllers] objectAtIndex:1];
  videoViewController = [[tabBarController viewControllers] objectAtIndex:2];
  imViewController = [[tabBarController viewControllers] objectAtIndex:3];
  settingsViewController = [[tabBarController viewControllers] objectAtIndex:4];

  loginViewController->mPortSIPSDK = portSIPSDK;

  videoViewController->portSIPSDK = portSIPSDK;
  imViewController->portSIPSDK = portSIPSDK;
  settingsViewController->portSIPSDK = portSIPSDK;

  internetReach = [Reachability reachabilityForInternetConnection];
  [self startNotifierNetwork];

  return YES;
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
  // Use this method to release shared resources, save user data, invalidate
  // timers, and store enough application state information to restore your
  // application to its current state in case it is terminated later.
  // If your application supports background execution, this method is called
  // instead of applicationWillTerminate: when the user quits.

  // Disable to save battery, or when you don't need incoming calls while APP is
  // in background.
  // When you need background, TCP and TLS SIP transport is save battery, UDP
  // takes more battery
  [portSIPSDK startKeepAwake];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
  // Called as part of the transition from the background to the inactive state;
  // here you can undo many of the changes made on entering the background.
  [portSIPSDK stopKeepAwake];
}

- (void)applicationWillTerminate:(UIApplication *)application {
  // Called when the application is about to terminate. Save data if
  // appropriate. See also applicationDidEnterBackground:.
}

- (BOOL)createConference:(PortSIPVideoRenderView *)conferenceVideoWindow {
  if (!_isConference) {
    int ret = [portSIPSDK createVideoConference:conferenceVideoWindow
                                     videoWidth:352
                                    videoHeight:288
                                         layout:0];
    if (ret != 0) {
      NSLog(@"Create Conference fail");
      _isConference = NO;
      return NO;
    }

    _isConference = YES;
    _conferenceId = ret;

    for (int i = LINE_BASE; i < MAX_LINES; i++) {
      if (sessionArray[i].sessionState) {
        if (sessionArray[i].holdState) {
          [portSIPSDK unHold:sessionArray[i].sessionId];
          sessionArray[i].holdState = NO;
        }
        [self joinToConference:sessionArray[i].sessionId];
      }
    }
  }

  return YES;
}

- (BOOL)joinToConference:(long)sessionId {
  if (_isConference) {
    int ret = [portSIPSDK joinToConference:sessionId];
    if (ret != 0) {
      NSLog(@"Join to Conference fail");
      return NO;
    } else {
      // Remove session remote video window, Only show conference video windows
      [portSIPSDK setRemoteVideoWindow:sessionId remoteVideoWindow:nil];
      [portSIPSDK sendVideo:sessionId sendState:YES];
      NSLog(@"Join to Conference success");
      return YES;
    }
  }
  return NO;
}

- (void)removeFromConference:(long)sessionId {
  if (_isConference) {

    int ret = [portSIPSDK removeFromConference:sessionId];
    if (ret != 0) {
      NSLog(@"Session %zd Remove from Conference fail", sessionId);
    } else {
      NSLog(@"Session %zd Remove from Conference success", sessionId);
    }
  }
}

- (void)destoryConference:(UIView *)viewRemoteVideo {
  if (_isConference) {

    for (int i = LINE_BASE; i < MAX_LINES; i++) {
      if (sessionArray[i].sessionState) {

        [portSIPSDK removeFromConference:sessionArray[i].sessionId];

        if (i != _activeLine) {
          if (!sessionArray[i].holdState) {
            [portSIPSDK hold:sessionArray[i].sessionId];
            sessionArray[i].holdState = YES;
          }
        }
      }
    }

    [portSIPSDK destroyConference];
    _isConference = NO;
    NSLog(@"DestoryConference");
  }
}

- (void)holdAllCall {
  for (int i = LINE_BASE; i < MAX_LINES; i++) {
    if (sessionArray[i].sessionState) {
      [portSIPSDK hold:sessionArray[i].sessionId];
      sessionArray[i].holdState = YES;
    }
  }
  NSLog(@"holdAllCall...");
}

- (void)unholdAllCall {
  for (int i = LINE_BASE; i < MAX_LINES; i++) {
    if (sessionArray[i].sessionState) {
      [portSIPSDK unHold:sessionArray[i].sessionId];
      sessionArray[i].holdState = NO;
    }
  }
  NSLog(@"unholdAllCall...");
}

- (void)muteAllCall {
  for (int i = LINE_BASE; i < MAX_LINES; i++) {
    if (sessionArray[i].sessionState) {
      [portSIPSDK muteSession:sessionArray[i].sessionId
            muteIncomingAudio:YES
            muteOutgoingAudio:YES
            muteIncomingVideo:YES
            muteOutgoingVideo:YES];
    }
  }
}

- (void)unMuteAllCall {
  for (int i = LINE_BASE; i < MAX_LINES; i++) {
    if (sessionArray[i].sessionState) {
      [portSIPSDK muteSession:sessionArray[i].sessionId
            muteIncomingAudio:NO
            muteOutgoingAudio:NO
            muteIncomingVideo:NO
            muteOutgoingVideo:NO];
    }
  }
}
@end
