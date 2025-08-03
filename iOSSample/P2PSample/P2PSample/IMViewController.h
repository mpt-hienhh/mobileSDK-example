//
//  IMViewController.h
//  SIPSample
//
//  Copyright (c) 2013 PortSIP Solutions, Inc. All rights reserved.
//

#import <UIKit/UIKit.h>
#import "Contact.h"

@interface IMViewController
    : UIViewController <UITextFieldDelegate, UITableViewDelegate,
                        UITableViewDataSource> {
@public
  PortSIPSDK *portSIPSDK;
}

@property(retain, nonatomic) IBOutlet UITextField *textContact;
@property(retain, nonatomic) IBOutlet UITextField *textMessage;
@property(nonatomic, retain) IBOutlet UITableView *tableView;

@property NSMutableArray *contacts;

- (IBAction)onSubscribeClick:(id)sender;
- (IBAction)onOnlineClick:(id)sender;
- (IBAction)onOfflineClick:(id)sender;
- (IBAction)onSendMessageClick:(id)sender;

// Instant Message/Presence Event
- (int)onSendMessageSuccess:(long)messageId;
- (int)onSendMessageFailure:(long)messageId
                     reason:(NSString *)reason
                       code:(int)code;

- (int)onPresenceRecvSubscribe:(long)subscribeId
               fromDisplayName:(NSString *)fromDisplayName
                          from:(NSString *)from
                       subject:(NSString *)subject;

- (void)onPresenceOnline:(NSString *)fromDisplayName
                    from:(NSString *)from
               stateText:(NSString *)stateText;
- (void)onPresenceOffline:(NSString *)fromDisplayName from:(NSString *)from;
@end

