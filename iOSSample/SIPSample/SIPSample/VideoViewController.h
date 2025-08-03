//
//  VideoViewController.h
//  SIPSample
//
//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//

#import <UIKit/UIKit.h>

@interface VideoViewController : UIViewController {
@public
  PortSIPSDK *portSIPSDK;
}

@property(retain, nonatomic) IBOutlet PortSIPVideoRenderView *viewLocalVideo;
@property(retain, nonatomic) IBOutlet PortSIPVideoRenderView *viewRemoteVideo;
@property (weak, nonatomic) IBOutlet PortSIPVideoRenderView *viewRemoteVideoSmall;
@property Boolean shareInSmallWindow;

- (void)onStartVideo:(long)sessionId;
- (void)onStopVideo:(long)sessionId;
- (void)actionSwitchRemote:(id)sender;
@end
