//
//  IPTableViewController.swift
//  SIPSample
//
//
import Foundation

protocol IPTableViewControllerDelegate {
    func done(_ ip: String)
}

class IPTableViewController: UITableViewController {
    let IOS_CELLULAR = "pdp_ip0"
    let IOS_WIFI = "en0"
    let IP_ADDR_IPv4 = "ipv4"
    let IP_ADDR_IPv6 = "ipv6"

    var ipKey: [String]!
    var ipArray: [String] = []
    var ipDict: [String: String]!
    var ipv4: String!
    var delegate: IPTableViewControllerDelegate!

    override func viewDidLoad() {
        super.viewDidLoad()

        // Uncomment the following line to preserve selection between presentations.
        // self.clearsSelectionOnViewWillAppear = NO;

        // Uncomment the following line to display an Edit button in the navigation bar for this view controller.
        // self.navigationItem.rightBarButtonItem = self.editButtonItem;
        //    ipArray = [NSMutableArray array];

        ipDict = getIPAddressesAll()

        ipKey = Array(ipDict.keys)

        for key in ipKey {
            if key == "en0/ipv4" {
                ipv4 = ipDict[key]!
            }
            ipArray.append(ipDict[key]!)
        }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

    // #pragma mark - Table view data source

    override func tableView(_: UITableView, numberOfRowsInSection _: NSInteger) -> Int {
        // Return the number of rows in the section.
        ipArray.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ID = "IPCell"

        var cell = tableView.dequeueReusableCell(withIdentifier: ID)

        if cell == nil {
            cell = UITableViewCell(style: UITableViewCell.CellStyle.subtitle, reuseIdentifier: ID)
        }

        cell?.textLabel?.text = ipArray[(indexPath as NSIndexPath).row]
        cell?.detailTextLabel?.text = ipKey[(indexPath as NSIndexPath).row]
        // Configure the cell...

        return cell!
    }

    override func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        delegate.done(ipArray[(indexPath as NSIndexPath).row])
    }

    @IBAction func done(id _: AnyObject) {
        dismiss(animated: true, completion: nil)
    }

    static func testGetIPAddress() -> String {
        var address = "error"
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return "" }
        guard let firstAddr = ifaddr else { return "" }

        // For each interface ...
        // var ptr = ifaddr

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            // for (var ptr = ifaddr; ptr != nil; ptr = ptr?.pointee.ifa_next) {
            var addr = ptr.pointee.ifa_addr.pointee

            if addr.sa_family == UInt8(AF_INET) {
                if String(cString: (ptr.pointee.ifa_name)!) == "en0" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(&addr, socklen_t(addr.sa_len),
                                &hostname, socklen_t(hostname.count),
                                nil, socklen_t(0), NI_NUMERICHOST)
                    address = String(cString: hostname)
                }
            }
        }

        freeifaddrs(ifaddr)

        return address
    }

    func testGetIPAddressAll() -> [String: String] {
        getIPAddress(true)
        //    [self getIPAddress:NO];
    }

    func getIPAddress(_: Bool) -> [String: String] {
        getIPAddressesAll()
    }

    func getIPAddressesAll() -> [String: String] {
        var addresses = [String: String](minimumCapacity: 8)

        var ifaddr: UnsafeMutablePointer<ifaddrs>?

        guard getifaddrs(&ifaddr) == 0 else { return addresses }
        guard let firstAddr = ifaddr else { return addresses }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let flags = Int32(ptr.pointee.ifa_flags)
            var addr = ptr.pointee.ifa_addr.pointee

            // Check for running IPv4, IPv6 interfaces. Skip the     loopback interface.
            if (flags & (IFF_UP | IFF_RUNNING | IFF_LOOPBACK)) == (IFF_UP | IFF_RUNNING) {
                if addr.sa_family == UInt8(AF_INET) || addr.sa_family == UInt8(AF_INET6) {
                    // Convert interface address to a human readable string:
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(&addr, socklen_t(addr.sa_len), &hostname, socklen_t(hostname.count),
                                   nil, socklen_t(0), NI_NUMERICHOST) == 0 {
                        if let address = String(validatingUTF8: hostname) {
                            let key = String(cString: (ptr.pointee.ifa_name)!) + "/" + (addr.sa_family == UInt8(AF_INET) ? IP_ADDR_IPv4 : IP_ADDR_IPv6)
                            addresses[key] = address
                        }
                    }
                }
            }
        }
        freeifaddrs(ifaddr)

        return addresses
    }
}
