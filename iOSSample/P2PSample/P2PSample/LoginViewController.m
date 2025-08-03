//
//  FirstViewController.m
//  SIPSample
//

//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//

#import "LoginViewController.h"
#import "IPTableViewController.h"
#include "AppDelegate.h"
#import <ifaddrs.h>
#import <arpa/inet.h>

@interface LoginViewController (getIP)
- (NSString *)getIPAddress;
@end

@implementation LoginViewController (getIP)
// Get IP Address
- (NSString *)getIPAddress {
  NSString *address = @"127.0.0.1";
  struct ifaddrs *interfaces = NULL;
  struct ifaddrs *temp_addr = NULL;
  int success = 0;
  // retrieve the current interfaces - returns 0 on success
  success = getifaddrs(&interfaces);
  if (success == 0) {
    // Loop through linked list of interfaces
    temp_addr = interfaces;
    while (temp_addr != NULL) {
      if (temp_addr->ifa_addr->sa_family == AF_INET) {

        if ([[NSString stringWithUTF8String:temp_addr->ifa_name]
                isEqualToString:@"en0"]) {
          // Check if interface is en0 which is the wifi connection on the
          // iPhone
          address =
              [NSString stringWithUTF8String:inet_ntoa(((struct sockaddr_in *)
                                                            temp_addr->ifa_addr)
                                                           ->sin_addr)];
          break;
        } else if ([[NSString stringWithUTF8String:temp_addr->ifa_name]
                       isEqualToString:@"pdp_ip0"]) {
          // Check if interface is pdp_ip0  which is the 3G/4G connection on the
          // iPhone
          address =
              [NSString stringWithUTF8String:inet_ntoa(((struct sockaddr_in *)
                                                            temp_addr->ifa_addr)
                                                           ->sin_addr)];
        }
      }
      temp_addr = temp_addr->ifa_next;
    }
  }
  // Free memory
  freeifaddrs(interfaces);
  return address;
}
@end

@implementation LoginViewController
@synthesize activityIndicator;
@synthesize viewStatus;
@synthesize labelStatus;
@synthesize labelDebugInfo;
@synthesize textSIPserver;
@synthesize textSIPPort;

- (void)viewDidLoad {
  [super viewDidLoad];
  // Do any additional setup after loading the view, typically from a nib.
  textSIPserver.delegate = self;
  textSIPPort.delegate = self;

  SIPInitialized = NO;
  SIPRegistered = NO;

  [labelDebugInfo setText:[NSString stringWithFormat:@"PortSIP VoIP SDK for iOS V%@", [mPortSIPSDK getVersion]]];

  self.textSIPserver.text = [IPTableViewController testGetIPAddress];
}

- (void)didReceiveMemoryWarning {
  [super didReceiveMemoryWarning];
  // Dispose of any resources that can be recreated.
}

- (void)keyboardWillShow:(NSNotification *)noti {
  float height = 216.0;
  CGRect frame = self.view.frame;
  frame.size = CGSizeMake(frame.size.width, frame.size.height - height);
  [UIView beginAnimations:@"Curl" context:nil];
  [UIView setAnimationDuration:0.30];
  [UIView setAnimationDelegate:self];
  [self.view setFrame:frame];
  [UIView commitAnimations];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
  // When the user presses return, take focus away from the text field so that
  // the keyboard is dismissed.
  NSTimeInterval animationDuration = 0.30f;
  [UIView beginAnimations:@"ResizeForKeyboard" context:nil];
  [UIView setAnimationDuration:animationDuration];
  CGRect rect = CGRectMake(0.0f, 0.0f, self.view.frame.size.width,
                           self.view.frame.size.height);
  self.view.frame = rect;
  [UIView commitAnimations];
  [textField resignFirstResponder];
  return YES;
}

- (void)textFieldDidBeginEditing:(UITextField *)textField {
  CGRect frame = textField.frame;
  int offset = frame.origin.y + 32 - (self.view.frame.size.height - 216.0);
  NSTimeInterval animationDuration = 0.30f;
  [UIView beginAnimations:@"ResizeForKeyBoard" context:nil];
  [UIView setAnimationDuration:animationDuration];

  float width = self.view.frame.size.width;
  float height = self.view.frame.size.height;

  if (offset > 0) {
    CGRect rect = CGRectMake(0.0f, -offset, width, height);
    self.view.frame = rect;
  }
  [UIView commitAnimations];
}

- (IBAction)onOnlineButtonClick:(id)sender {
  if (SIPInitialized) {
    [labelDebugInfo setText:@"You already Initialized, UnInitialize first!"];
    return;
  }

  [activityIndicator startAnimating];

  NSString *kUserName = @"P2P";
  NSString *kPassword = @"P2P";
  NSString *kUserDomain = nil;
  NSString *kSIPAddress = textSIPserver.text;
  NSLog(@"%@", kSIPAddress);
  int kSIPPort = [textSIPPort.text intValue];

  if ([kUserName length] < 1) {
    [self showAlertView:@"Please enter user name!"];
    return;
  }

  if ([kPassword length] < 1) {
    [self showAlertView:@"Please enter password!"];
    return;
  }

  if ([kSIPAddress length] < 1) {
    [self showAlertView:@"Please enter SIP Address!"];
    return;
  }

  int ret = [mPortSIPSDK initialize:TRANSPORT_UDP
                            localIP:kSIPAddress
                       localSIPPort:kSIPPort
                           loglevel:PORTSIP_LOG_NONE
                            logPath:NULL
                            maxLine:8
                              agent:@"PortSIP SDK for IOS"
                   audioDeviceLayer:0
                   videoDeviceLayer:0
            TLSCertificatesRootPath:@""
                      TLSCipherList:@""
               verifyTLSCertificate:NO
                         dnsServers:@""
            ];

  if (ret != 0) {
    [mPortSIPSDK unInitialize];
    NSLog(@"initialize failure ErrorCode = %d", ret);
    return;
  }

  if ([kUserDomain length] < 1) {
    kUserDomain = kSIPAddress;
  }

  ret = [mPortSIPSDK setUser:kUserName
                 displayName:@""
                    authName:@""
                    password:kPassword
                  userDomain:@""
                   SIPServer:@""
               SIPServerPort:0
                  STUNServer:@""
              STUNServerPort:0
              outboundServer:@""
          outboundServerPort:0];

  if (ret != 0) {
    NSLog(@"setUser failure ErrorCode = %d", ret);
    return;
  }

  int rt = [mPortSIPSDK setLicenseKey:@"PORTSIP_TEST_LICENSE"];
  UIApplicationState state = [UIApplication sharedApplication].applicationState;
  if (state == UIApplicationStateBackground) {
    NSLog(@"setLicenseKey %d", rt);
  } else {
    if (rt == ECoreTrialVersionLicenseKey) {
         [self showAlertView:@"This trial version SDK just allows short "
         @"conversation, you can't heairng anyting after "
         @"2-3 minutes, contact us: sales@portsip.com to "
         @"buy official version."];
        NSLog(@"setLicenseKey failure ErrorCode = %d", rt);
    } else if (rt == ECoreWrongLicenseKey) {
       [self showAlertView:@"The wrong license key was detected, please check "
       @"with sales@portsip.com or support@portsip.com"];
      NSLog(@"setLicenseKey failure ErrorCode = %d", rt);
      return;
    } else if (rt == ECoreTrialVersionExpired) {
        [self showAlertView:@"This trial version SDK has expired, please "
        @"download new version at "
        @"http://www.portsip.com/downloads.html."];
      NSLog(@"setLicenseKey failure ErrorCode = %d", rt);
      return;
    }
  }

  [labelDebugInfo setText:@"Initialize success"];
  [viewStatus setBackgroundColor:[UIColor greenColor]];
  [activityIndicator stopAnimating];
  [labelStatus setText:@"Initialize success"];

  [mPortSIPSDK addAudioCodec:AUDIOCODEC_PCMA];
  [mPortSIPSDK addAudioCodec:AUDIOCODEC_PCMU];
  [mPortSIPSDK addAudioCodec:AUDIOCODEC_SPEEX];
  [mPortSIPSDK addAudioCodec:AUDIOCODEC_G729];

  //[mPortSIPSDK addAudioCodec:AUDIOCODEC_GSM];
  //[mPortSIPSDK addAudioCodec:AUDIOCODEC_ILBC];
  //[mPortSIPSDK addAudioCodec:AUDIOCODEC_AMR];
  //[mPortSIPSDK addAudioCodec:AUDIOCODEC_SPEEXWB];
  [mPortSIPSDK addAudioCodec:AUDIOCODEC_DTMF];

  //[mPortSIPSDK addVideoCodec:VIDEO_CODEC_H263];
  //[mPortSIPSDK addVideoCodec:VIDEO_CODEC_H263_1998];
  [mPortSIPSDK addVideoCodec:VIDEO_CODEC_H264];

  [mPortSIPSDK setVideoBitrate:-1 bitrateKbps:300]; // video send
                                                    // bitrate,300kbps
  [mPortSIPSDK setVideoFrameRate:-1 frameRate:10];
  [mPortSIPSDK setVideoResolution:352 height:288];
  [mPortSIPSDK setAudioSamples:20 maxPtime:60]; // ptime 20

  // 1 - FrontCamra 0 - BackCamra
  [mPortSIPSDK setVideoDeviceId:1];

  // enable video RTCP nack
  [mPortSIPSDK setVideoNackStatus:YES];

  // enable srtp
  //[mPortSIPSDK setSrtpPolicy:SRTP_POLICY_FORCE];

  NSString *sipURL = nil;
  if (kSIPPort == 5060)
    sipURL =
        [[NSString alloc] initWithFormat:@"sip:%@:%@", kUserName, kUserDomain];
  else
    sipURL = [[NSString alloc]
        initWithFormat:@"sip:%@:%@:%d", kUserName, kUserDomain, kSIPPort];
  AppDelegate *appDelegate =
      (AppDelegate *)[[UIApplication sharedApplication] delegate];
  appDelegate.sipURL = sipURL;

  SIPInitialized = YES;
};

- (IBAction)onOfflineButtonClick:(id)sender {
  if (SIPInitialized) {
    //        [mPortSIPSDK unRegisterServer];
    [mPortSIPSDK unInitialize];
    [viewStatus setBackgroundColor:[UIColor redColor]];
    [labelStatus setText:[NSString stringWithFormat:@"unInitialize"]];
    [labelDebugInfo setText:[NSString stringWithFormat:@"unInitialize"]];

    SIPRegistered = NO;
    SIPInitialized = NO;
  }
};

- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender {
  if ([segue.identifier isEqualToString:@"IP"]) {
    UINavigationController *nav = [segue destinationViewController];
    IPTableViewController *ipTableView = [nav viewControllers][0];
    ipTableView.delegate = self;
  }
}

- (void)showAlertView:(NSString*) message
{
    //create alertcontroller object
   UIAlertController *alertView = [UIAlertController alertControllerWithTitle:@"Information" message:message preferredStyle:UIAlertControllerStyleAlert];
   //add action
   [alertView addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
   handler:nil]];
     
   [self presentViewController:alertView animated:YES completion:nil];
}

- (void)done:(NSString *)ip {
  self.textSIPserver.text = ip;
  [self dismissViewControllerAnimated:YES completion:nil];
}

- (int)onRegisterSuccess:(int)statusCode withStatusText:(NSString*)statusText {
  return 0;
}

- (int)onRegisterFailure:(int)statusCode withStatusText:(NSString*)statusText {
  return 0;
};
@end
