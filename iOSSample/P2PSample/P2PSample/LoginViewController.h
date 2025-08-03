//
//  FirstViewController.h
//  SIPSample
//

//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//

#import <UIKit/UIKit.h>
#import "IPTableViewController.h"

@interface LoginViewController
    : UIViewController <UITextFieldDelegate, IPTableViewControllerDelegate> {
@public
  PortSIPSDK *mPortSIPSDK;
@protected
  BOOL SIPInitialized;
  BOOL SIPRegistered;
}
@property(nonatomic, retain)
    IBOutlet UIActivityIndicatorView *activityIndicator;
@property(retain, nonatomic) IBOutlet UIView *viewStatus;
@property(retain, nonatomic) IBOutlet UILabel *labelStatus;
@property(retain, nonatomic) IBOutlet UILabel *labelDebugInfo;

@property(retain, nonatomic) IBOutlet UITextField *textSIPserver;
@property(retain, nonatomic) IBOutlet UITextField *textSIPPort;
- (IBAction)onOnlineButtonClick:(id)sender;
- (IBAction)onOfflineButtonClick:(id)sender;

- (int)onRegisterSuccess:(int)statusCode withStatusText:(NSString*)statusText;
- (int)onRegisterFailure:(int)statusCode withStatusText:(NSString*)statusText;
@end
