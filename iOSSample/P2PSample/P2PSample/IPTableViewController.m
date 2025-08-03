//
//  IPTableViewController.m
//  SIPSample
//
//

#import "IPTableViewController.h"
#import <ifaddrs.h>
#import <arpa/inet.h>
#import <net/if.h>

#define IOS_CELLULAR @"pdp_ip0"
#define IOS_WIFI @"en0"
#define IP_ADDR_IPv4 @"ipv4"
#define IP_ADDR_IPv6 @"ipv6"

@interface IPTableViewController ()

@end

@implementation IPTableViewController

- (id)initWithStyle:(UITableViewStyle)style {
  self = [super initWithStyle:style];
  if (self) {
    // Custom initialization
  }
  return self;
}

- (void)viewDidLoad {
  [super viewDidLoad];

  // Uncomment the following line to preserve selection between presentations.
  // self.clearsSelectionOnViewWillAppear = NO;

  // Uncomment the following line to display an Edit button in the navigation
  // bar for this view controller.
  // self.navigationItem.rightBarButtonItem = self.editButtonItem;
  _ipArray = [NSMutableArray array];

  [IPTableViewController testGetIPAddress];
  _ipDict = [self testGetIPAddressAll];

  _ipKey = [_ipDict allKeys];
  [_ipKey enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL *stop) {
    if ([obj isEqualToString:@"en0/ipv4"]) {
      self->_ipv4 = self->_ipDict[obj];
    }
    [self->_ipArray addObject:self->_ipDict[obj]];
  }];
}

- (void)didReceiveMemoryWarning {
  [super didReceiveMemoryWarning];
  // Dispose of any resources that can be recreated.
}

#pragma mark - Table view data source

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
  // Return the number of rows in the section.
  return _ipArray.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
  static NSString *ID = @"Cell";

  UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:ID];

  if (cell == nil) {
    cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                  reuseIdentifier:ID];
  }

  cell.textLabel.text = _ipArray[indexPath.row];
  cell.detailTextLabel.text = _ipKey[indexPath.row];
  // Configure the cell...

  return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
  [self.delegate done:_ipArray[indexPath.row]];
}

- (IBAction)done:(id)sender {
  [self dismissViewControllerAnimated:YES completion:nil];
}

+ (NSString *)testGetIPAddress {
  NSString *address = @"error";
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
        // Check if interface is en0 which is the wifi connection on the iPhone
        if ([[NSString stringWithUTF8String:temp_addr->ifa_name]
                isEqualToString:@"en0"]) {
          // Get NSString from C String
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

- (NSDictionary *)testGetIPAddressAll {
  return [self getIPAddress:YES];
  //    [self getIPAddress:NO];
}

- (NSDictionary *)getIPAddress:(BOOL)preferIPv4 {

  NSDictionary *addresses = [self getIPAddressesAll];
  //    NSLog(@"addresses: %@", addresses);

  return addresses;
}

- (NSDictionary *)getIPAddressesAll {
  NSMutableDictionary *addresses =
      [NSMutableDictionary dictionaryWithCapacity:8];

  // retrieve the current interfaces - returns 0 on success
  struct ifaddrs *interfaces;

  if (!getifaddrs(&interfaces)) {
    // Loop through linked list of interfaces
    struct ifaddrs *interface;
    for (interface = interfaces; interface; interface = interface->ifa_next) {
      if (!(interface->ifa_flags & IFF_UP) ||
          (interface->ifa_flags & IFF_LOOPBACK)) {
        continue; // deeply nested code harder to read
      }
      char addrBuf[INET6_ADDRSTRLEN];
      const struct sockaddr_in *addr =
          (const struct sockaddr_in *)interface->ifa_addr;
      NSString *key;
      if (addr &&
          (addr->sin_family == AF_INET || addr->sin_family == AF_INET6)) {

        NSString *name = [NSString stringWithUTF8String:interface->ifa_name];

        if (addr->sin_family == AF_INET) {
          if (inet_ntop(addr->sin_family, &addr->sin_addr, addrBuf,
                        sizeof(addrBuf))) {
            key = [NSString stringWithFormat:@"%@/%@", name, IP_ADDR_IPv4];
          }
        } else {
          const struct sockaddr_in6 *addr6 =
              (const struct sockaddr_in6 *)interface->ifa_addr;
          if (inet_ntop(AF_INET6, &addr6->sin6_addr, addrBuf,
                        INET6_ADDRSTRLEN)) {
            key = [NSString stringWithFormat:@"%@/%@", name, IP_ADDR_IPv6];
          }
        }
        addresses[key] = [NSString stringWithUTF8String:addrBuf];
      }
    }

    // Free memory
    freeifaddrs(interfaces);
  }
  return [addresses count] ? addresses : nil;
}

@end
