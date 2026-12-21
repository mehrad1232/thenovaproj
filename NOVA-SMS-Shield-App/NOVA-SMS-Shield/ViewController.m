#import "ViewController.h"
#import <sqlite3.h>

@interface NOVAMessage : NSObject
@property(nonatomic,copy) NSString *sender;
@property(nonatomic,copy) NSString *body;
@property(nonatomic,copy) NSString *dateText;
@property(nonatomic) NSInteger score;
@end
@implementation NOVAMessage
@end

@interface ViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property(nonatomic,strong) NSMutableArray<NOVAMessage *> *messages;
@property(nonatomic,strong) NSMutableArray<NOVAMessage *> *visibleMessages;
@property(nonatomic,strong) NSMutableSet<NSString *> *hiddenSenders;
@property(nonatomic,strong) UITableView *tableView;
@property(nonatomic,strong) UILabel *countLabel;
@property(nonatomic,strong) UISearchBar *searchBar;
@property(nonatomic,strong) UISegmentedControl *filter;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.messages = [NSMutableArray array];
    self.visibleMessages = [NSMutableArray array];
    [self loadHiddenSenders];
    self.view.backgroundColor = [UIColor colorWithRed:0.035 green:0.047 blue:0.09 alpha:1];
    [self buildInterface];
    [self scanMessages];
}

- (UIColor *)panelColor { return [UIColor colorWithRed:0.075 green:0.09 blue:0.15 alpha:1]; }
- (UIColor *)accentColor { return [UIColor colorWithRed:0.30 green:0.72 blue:1 alpha:1]; }

- (void)buildInterface {
    UIScrollView *root = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    root.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:root];

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(18, 22, self.view.bounds.size.width-36, 112)];
    UILabel *brand = [[UILabel alloc] initWithFrame:CGRectMake(0, 4, header.bounds.size.width, 38)];
    brand.text = @"NOVA  /  SMS SHIELD";
    brand.textColor = UIColor.whiteColor; brand.font = [UIFont boldSystemFontOfSize:23];
    [header addSubview:brand];
    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(1, 43, header.bounds.size.width, 24)];
    sub.text = @"SMART MESSAGE PROTECTION"; sub.textColor = [self accentColor];
    sub.font = [UIFont boldSystemFontOfSize:10]; sub.text = [sub.text stringByAppendingString:@"   •   ON-DEVICE"];
    [header addSubview:sub];
    [root addSubview:header];

    UIView *summary = [[UIView alloc] initWithFrame:CGRectMake(18, 139, self.view.bounds.size.width-36, 82)];
    summary.backgroundColor = [self panelColor]; summary.layer.cornerRadius = 17;
    UILabel *caption = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, 240, 20)];
    caption.text = @"MESSAGES ANALYZED"; caption.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    caption.font = [UIFont boldSystemFontOfSize:10]; [summary addSubview:caption];
    self.countLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 32, 250, 40)];
    self.countLabel.text = @"0"; self.countLabel.textColor = UIColor.whiteColor;
    self.countLabel.font = [UIFont boldSystemFontOfSize:30]; [summary addSubview:self.countLabel];
    [root addSubview:summary];

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(10, 231, self.view.bounds.size.width-20, 48)];
    self.searchBar.delegate = self; self.searchBar.placeholder = @"Search sender or message";
    self.searchBar.barStyle = UIBarStyleBlack; self.searchBar.translucent = NO;
    self.searchBar.backgroundImage = [UIImage new]; self.searchBar.backgroundColor = self.view.backgroundColor;
    [root addSubview:self.searchBar];

    self.filter = [[UISegmentedControl alloc] initWithItems:@[@"All", @"Suspected", @"Hidden"]];
    self.filter.frame = CGRectMake(18, 281, self.view.bounds.size.width-36, 34);
    self.filter.selectedSegmentIndex = 0; [self.filter addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventValueChanged];
    [root addSubview:self.filter];

    UIButton *refresh = [UIButton buttonWithType:UIButtonTypeSystem];
    refresh.frame = CGRectMake(18, 324, self.view.bounds.size.width-36, 42);
    refresh.backgroundColor = [self accentColor]; refresh.layer.cornerRadius = 12;
    [refresh setTitle:@"SCAN MESSAGES AGAIN" forState:UIControlStateNormal];
    [refresh setTitleColor:[UIColor colorWithRed:0.02 green:0.05 blue:0.1 alpha:1] forState:UIControlStateNormal];
    refresh.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    [refresh addTarget:self action:@selector(scanMessages) forControlEvents:UIControlEventTouchUpInside];
    [root addSubview:refresh];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 377, self.view.bounds.size.width, MAX(360, self.view.bounds.size.height-377)) style:UITableViewStylePlain];
    self.tableView.backgroundColor = self.view.backgroundColor; self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:.08];
    self.tableView.dataSource = self; self.tableView.delegate = self; self.tableView.rowHeight = 76;
    self.tableView.scrollEnabled = NO; [root addSubview:self.tableView];
    root.contentSize = CGSizeMake(self.view.bounds.size.width, 377 + MAX(360, self.view.bounds.size.height-377));
}

- (NSString *)hiddenPath {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return [[paths firstObject] stringByAppendingPathComponent:@"hidden-senders.plist"];
}
- (void)loadHiddenSenders {
    NSArray *saved = [NSArray arrayWithContentsOfFile:[self hiddenPath]];
    self.hiddenSenders = [NSMutableSet setWithArray:saved ?: @[]];
}
- (void)saveHiddenSenders {
    [[self.hiddenSenders allObjects] writeToFile:[self hiddenPath] atomically:YES];
}

- (NSInteger)scoreBody:(NSString *)body {
    NSString *s = (body ?: @"").lowercaseString;
    NSArray *terms = @[@"برنده", @"جایزه", @"فوری", @"تخفیف", @"شارژ رایگان", @"لغو11", @"لغو 11",
                       @"تبریک", @"وام", @"سرمایه گذاری", @"کلیک کنید", @"خرید", @"درآمد",
                       @"winner", @"prize", @"free", @"discount", @"urgent", @"claim", @"unsubscribe"];
    NSInteger score = 0;
    for (NSString *term in terms) if ([s containsString:term]) score += 2;
    if ([s containsString:@"http://"] || [s containsString:@"https://"] || [s containsString:@"www."]) score += 2;
    if ([s containsString:@"%"] || [s containsString:@"ریال"]) score += 1;
    return MIN(score, 10);
}

- (void)scanMessages {
    [self.messages removeAllObjects];
    const char *path = "/var/mobile/Library/SMS/sms.db";
    sqlite3 *db = NULL;
    if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK) {
        const char *sql = "SELECT m.text, h.id, m.date FROM message m LEFT JOIN handle h ON m.handle_id=h.ROWID WHERE m.text IS NOT NULL ORDER BY m.date DESC LIMIT 500";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                const unsigned char *body = sqlite3_column_text(stmt, 0);
                const unsigned char *sender = sqlite3_column_text(stmt, 1);
                NOVAMessage *item = [NOVAMessage new];
                item.body = body ? [NSString stringWithUTF8String:(const char *)body] : @"";
                item.sender = sender ? [NSString stringWithUTF8String:(const char *)sender] : @"Unknown";
                item.score = [self scoreBody:item.body];
                item.dateText = item.score >= 4 ? @"POTENTIAL SPAM" : @"MESSAGE";
                [self.messages addObject:item];
            }
            sqlite3_finalize(stmt);
        }
        sqlite3_close(db);
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"SMS database unavailable"
            message:@"NOVA could not read sms.db. On a jailbroken device, check the app's installation location and filesystem permissions."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show];
    }
    self.countLabel.text = [NSString stringWithFormat:@"%lu", (unsigned long)self.messages.count];
    [self applyFilter];
}

- (void)applyFilter {
    [self.visibleMessages removeAllObjects];
    NSString *query = self.searchBar.text.lowercaseString ?: @"";
    for (NOVAMessage *m in self.messages) {
        BOOL hidden = [self.hiddenSenders containsObject:m.sender];
        BOOL suspected = m.score >= 4;
        if (self.filter.selectedSegmentIndex == 1 && !suspected) continue;
        if (self.filter.selectedSegmentIndex == 2 && !hidden) continue;
        if (self.filter.selectedSegmentIndex != 2 && hidden) continue;
        if (query.length && ![m.sender.lowercaseString containsString:query] && ![m.body.lowercaseString containsString:query]) continue;
        [self.visibleMessages addObject:m];
    }
    [self.tableView reloadData];
}
- (void)filterChanged { [self applyFilter]; }
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText { [self applyFilter]; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.visibleMessages.count; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"message";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse];
    NOVAMessage *m = self.visibleMessages[indexPath.row];
    cell.backgroundColor = self.view.backgroundColor; cell.textLabel.textColor = UIColor.whiteColor;
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:.68 alpha:1];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14]; cell.detailTextLabel.font = [UIFont systemFontOfSize:11];
    cell.textLabel.text = [NSString stringWithFormat:@"%@   %@", m.sender, m.score >= 4 ? @"⚠" : @""];
    NSString *preview = [m.body stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    cell.detailTextLabel.text = preview.length > 76 ? [[preview substringToIndex:76] stringByAppendingString:@"…"] : preview;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator; cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NOVAMessage *m = self.visibleMessages[indexPath.row];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:m.sender message:m.body preferredStyle:UIAlertControllerStyleActionSheet];
    NSString *title = [self.hiddenSenders containsObject:m.sender] ? @"Unhide sender in NOVA" : @"Hide sender in NOVA";
    [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        if ([self.hiddenSenders containsObject:m.sender]) [self.hiddenSenders removeObject:m.sender];
        else [self.hiddenSenders addObject:m.sender];
        [self saveHiddenSenders]; [self applyFilter];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) sheet.popoverPresentationController.sourceView = self.view;
    [self presentViewController:sheet animated:YES completion:nil];
}
@end