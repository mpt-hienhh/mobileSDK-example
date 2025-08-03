//
//  IPTableViewController.h
//  SIPSample
//
//

#import <UIKit/UIKit.h>

@protocol IPTableViewControllerDelegate <NSObject>

- (void)done:(NSString*)ip;

@end

@interface IPTableViewController : UITableViewController

@property (nonatomic, strong) NSArray *ipKey;
@property (nonatomic, strong) NSMutableArray *ipArray;
@property (nonatomic, strong) NSDictionary *ipDict;
@property (nonatomic, copy) NSString *ipv4;
@property (nonatomic, weak) id<IPTableViewControllerDelegate> delegate;
- (IBAction)done:(id)sender;
+ (NSString*)testGetIPAddress;
@end
