#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <sqlite3.h>

static NSString * const kNOVAStore = @"/var/mobile/Library/Preferences/com.nova.smsshield.plist";
static NSDictionary *NOVAReadStore(void) {
    NSDictionary *d=[NSDictionary dictionaryWithContentsOfFile:kNOVAStore];
    return d ?: @{};
}
static void NOVAWriteStore(NSDictionary *d) {
    [d writeToFile:kNOVAStore atomically:YES];
}
static NSString *NOVANormalize(NSString *value) {
    if (!value) return @"";
    NSMutableString *s=[value.lowercaseString mutableCopy];
    NSDictionary *digits=@{@"۰":@"0",@"۱":@"1",@"۲":@"2",@"۳":@"3",@"۴":@"4",@"۵":@"5",@"۶":@"6",@"۷":@"7",@"۸":@"8",@"۹":@"9",
                           @"٠":@"0",@"١":@"1",@"٢":@"2",@"٣":@"3",@"٤":@"4",@"٥":@"5",@"٦":@"6",@"٧":@"7",@"٨":@"8",@"٩":@"9"};
    [digits enumerateKeysAndObjectsUsingBlock:^(NSString *k,NSString *v,BOOL *stop){[s replaceOccurrencesOfString:k withString:v options:0 range:NSMakeRange(0,s.length)];}];
    [s replaceOccurrencesOfString:@"ي" withString:@"ی" options:0 range:NSMakeRange(0,s.length)];
    [s replaceOccurrencesOfString:@"ك" withString:@"ک" options:0 range:NSMakeRange(0,s.length)];
    return s;
}
static NSInteger NOVAScore(NSString *body, NSString **reasonOut) {
    NSString *s=NOVANormalize(body);
    if (!s.length) { if(reasonOut)*reasonOut=@"Empty message"; return 0; }
    NSInteger score=0;
    NSMutableArray *reasons=[NSMutableArray array];
    NSArray *strong=@[@"برنده شدید",@"شما برنده",@"جایزه نقدی",@"دریافت جایزه",@"کلیک کنید",@"وارد لینک",@"ثبت نام فوری",@"پرداخت فوری",@"حساب شما مسدود",@"تایید حساب",@"اطلاعات بانکی",@"رمز پویا را ارسال",@"برداشت غیرمجاز",
                      @"you won",@"you are a winner",@"claim your prize",@"verify your account",@"account suspended",@"urgent payment",@"limited time offer",@"claim now",@"free gift",@"gift card"];
    NSArray *medium=@[@"جایزه",@"برنده",@"تخفیف",@"فروش ویژه",@"فوری",@"رایگان",@"هدیه",@"وام فوری",@"درآمد میلیونی",@"سرمایه گذاری",@"سود تضمینی",@"شارژ رایگان",@"کد تخفیف",@"خرید اقساطی",@"ارسال عدد",@"لغو 11",@"لغو11",
                      @"winner",@"prize",@"discount",@"sale",@"offer",@"free",@"bonus",@"loan",@"investment",@"profit",@"unsubscribe",@"congratulations",@"cashback"];
    for(NSString *w in strong) if([s containsString:w]) {score+=4;[reasons addObject:w];}
    for(NSString *w in medium) if([s containsString:w]) {score+=2;[reasons addObject:w];}
    NSRegularExpression *url=[NSRegularExpression regularExpressionWithPattern:@"(https?://|www\\.)[^\\s]+" options:NSRegularExpressionCaseInsensitive error:nil];
    NSUInteger urls=[url numberOfMatchesInString:s options:0 range:NSMakeRange(0,s.length)];
    if(urls){score+=2;[reasons addObject:@"Contains a link"];}
    NSArray *shorteners=@[@"bit.ly",@"tinyurl",@"t.co",@"goo.gl",@"rb.gy",@"is.gd",@"cutt.ly",@"shorturl"];
    for(NSString *host in shorteners) if([s containsString:host]) {score+=3;[reasons addObject:@"Shortened URL"];break;}
    NSRegularExpression *percent=[NSRegularExpression regularExpressionWithPattern:@"[0-9]{1,3}\\s*%" options:0 error:nil];
    if([percent numberOfMatchesInString:s options:0 range:NSMakeRange(0,s.length)] && ([s containsString:@"تخفیف"]||[s containsString:@"discount"]||[s containsString:@"off"])) {score+=2;[reasons addObject:@"Discount claim"];}
    if([s containsString:@"http://"]) {score++;[reasons addObject:@"Insecure HTTP"];}
    NSArray *money=@[@"ریال",@"تومان",@"دلار",@"واریز",@"کارت به کارت",@"شماره کارت",@"cvv2",@"رمز"];
    NSInteger moneyHits=0; for(NSString *w in money) if([s containsString:w]) moneyHits++;
    if(moneyHits>=2){score+=2;[reasons addObject:@"Financial request"];}
    if([s containsString:@"لغو"] && ([s containsString:@"11"]||[s containsString:@"unsubscribe"])) score+=1;
    // Common verification-code messages are less likely to be spam unless another strong signal exists.
    BOOL otp=([s containsString:@"کد تایید"]||[s containsString:@"کد تأیید"]||[s containsString:@"verification code"]||[s containsString:@"one-time code"]);
    if(otp && score<5) score=MAX(0,score-2);
    if(reasonOut)*reasonOut=reasons.count?[[reasons valueForKey:@"description"] componentsJoinedByString:@" · "]:@"No strong spam signals";
    return MIN(score,20);
}

@interface NOVAItem : NSObject
@property(nonatomic,copy) NSString *sender;
@property(nonatomic,copy) NSString *body;
@property(nonatomic,copy) NSString *reason;
@property(nonatomic,assign) NSInteger score;
@property(nonatomic,assign) BOOL blocked;
@end
@implementation NOVAItem @end

static NSArray<NOVAItem *> *NOVAScan(void) {
    NSMutableArray *out=[NSMutableArray array];
    sqlite3 *db=NULL;
    const char *path="/var/mobile/Library/SMS/sms.db";
    if(sqlite3_open_v2(path,&db,SQLITE_OPEN_READONLY|SQLITE_OPEN_NOMUTEX,NULL)!=SQLITE_OK){if(db)sqlite3_close(db);return out;}
    const char *sql="SELECT COALESCE(h.id,'Unknown'), COALESCE(m.text,'') FROM message m LEFT JOIN handle h ON m.handle_id=h.ROWID WHERE m.text IS NOT NULL AND m.text != '' ORDER BY m.date DESC LIMIT 1000";
    sqlite3_stmt *stmt=NULL;
    if(sqlite3_prepare_v2(db,sql,-1,&stmt,NULL)==SQLITE_OK){
        while(sqlite3_step(stmt)==SQLITE_ROW){
            const unsigned char *a=sqlite3_column_text(stmt,0),*b=sqlite3_column_text(stmt,1);
            NSString *sender=a?[NSString stringWithUTF8String:(const char *)a]:@"Unknown";
            NSString *body=b?[NSString stringWithUTF8String:(const char *)b]:@"";
            NSString *reason=nil; NSInteger score=NOVAScore(body,&reason);
            if(score>=2){NOVAItem *it=[NOVAItem new];it.sender=sender;it.body=body;it.score=score;it.reason=reason;[out addObject:it];}
        }
    }
    if(stmt)sqlite3_finalize(stmt);
    sqlite3_close(db);
    return out;
}

@interface NOVAShieldController : UIViewController <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UISearchBar *search;
@property(nonatomic,strong) UISegmentedControl *filter;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UILabel *total;
@property(nonatomic,strong) UILabel *risk;
@property(nonatomic,strong) UIActivityIndicatorView *spinner;
@property(nonatomic,strong) NSArray<NOVAItem *> *items;
@property(nonatomic,strong) NSMutableSet<NSString *> *selected;
@property(nonatomic,strong) NSMutableSet<NSString *> *blocked;
@property(nonatomic,strong) NSTimer *autoTimer;
@property(nonatomic,assign) BOOL scanning;
@end

@implementation NOVAShieldController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"NOVA SHIELD";
    self.view.backgroundColor=[UIColor colorWithRed:.035 green:.047 blue:.085 alpha:1];
    self.selected=[NSMutableSet set];
    self.blocked=[NSMutableSet setWithArray:NOVAReadStore()[@"blocked"]?:@[]];
    self.items=@[];
    [self buildUI];
    UIUserNotificationSettings *notificationSettings=[UIUserNotificationSettings settingsForTypes:(UIUserNotificationTypeAlert|UIUserNotificationTypeSound|UIUserNotificationTypeBadge) categories:nil];
    [[UIApplication sharedApplication] registerUserNotificationSettings:notificationSettings];
    [self scanNow];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.autoTimer invalidate];
    NSDictionary *prefs=NOVAReadStore();
    BOOL enabled=[prefs[@"autoScan"] respondsToSelector:@selector(boolValue)]?[prefs[@"autoScan"] boolValue]:YES;
    NSInteger minutes=[prefs[@"scanMinutes"] respondsToSelector:@selector(integerValue)]?[prefs[@"scanMinutes"] integerValue]:5;
    if(enabled) self.autoTimer=[NSTimer scheduledTimerWithTimeInterval:MAX(1,minutes)*60 target:self selector:@selector(scanNow) userInfo:nil repeats:YES];
}
- (void)viewWillDisappear:(BOOL)animated {[super viewWillDisappear:animated];[self.autoTimer invalidate];self.autoTimer=nil;}
- (UIColor *)panel {return [UIColor colorWithRed:.075 green:.095 blue:.15 alpha:1];}
- (UIColor *)accent {return [UIColor colorWithRed:.28 green:.72 blue:1 alpha:1];}
- (UILabel *)label:(NSString *)text size:(CGFloat)size color:(UIColor *)color weight:(UIFontWeight)weight {
    UILabel *l=[UILabel new];l.text=text;l.textColor=color;l.font=[UIFont systemFontOfSize:size weight:weight];return l;
}
- (UIButton *)button:(NSString *)title color:(UIColor *)color action:(SEL)action {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    b.backgroundColor=color;b.layer.cornerRadius=12;[b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)buildUI {
    self.navigationController.navigationBar.barStyle=UIBarStyleBlack;
    self.navigationController.navigationBar.tintColor=self.accent;
    UIView *hero=[UIView new];hero.backgroundColor=self.panel;hero.layer.cornerRadius=18;hero.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:hero];
    UILabel *brand=[self label:@"NOVA  /  SMS INTELLIGENCE 3.0" size:18 color:UIColor.whiteColor weight:UIFontWeightBold];
    brand.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:brand];
    UILabel *sub=[self label:@"JAILBREAK EDITION  ·  iOS 12.5.8" size:10 color:self.accent weight:UIFontWeightBold];
    sub.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:sub];
    self.total=[self label:@"0" size:30 color:UIColor.whiteColor weight:UIFontWeightBold];self.total.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:self.total];
    UILabel *totalCaption=[self label:@"SUSPICIOUS MESSAGES" size:9 color:[UIColor colorWithWhite:.7 alpha:1] weight:UIFontWeightBold];totalCaption.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:totalCaption];
    self.risk=[self label:@"0 HIGH RISK" size:11 color:[UIColor colorWithRed:.98 green:.47 blue:.43 alpha:1] weight:UIFontWeightBold];self.risk.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:self.risk];
    self.status=[self label:@"Preparing scanner…" size:11 color:[UIColor colorWithWhite:.68 alpha:1] weight:UIFontWeightMedium];self.status.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.status];
    self.spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];self.spinner.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.spinner];
    self.search=[[UISearchBar alloc] initWithFrame:CGRectZero];self.search.delegate=self;self.search.placeholder=@"Search sender, text or signal";self.search.barStyle=UIBarStyleBlack;self.search.translucent=NO;self.search.backgroundImage=[UIImage new];self.search.backgroundColor=self.view.backgroundColor;self.search.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.search];
    self.filter=[[UISegmentedControl alloc] initWithItems:@[@"All",@"Risk",@"Blocked"]];self.filter.selectedSegmentIndex=0;self.filter.translatesAutoresizingMaskIntoConstraints=NO;[self.filter addTarget:self action:@selector(refreshList) forControlEvents:UIControlEventValueChanged];[self.view addSubview:self.filter];
    UIStackView *actions=[[UIStackView alloc] initWithArrangedSubviews:@[
        [self button:@"LOCAL BLOCK" color:[UIColor colorWithRed:.42 green:.30 blue:.82 alpha:1] action:@selector(blockSelected)],
        [self button:@"REMOVE" color:[UIColor colorWithRed:.12 green:.48 blue:.43 alpha:1] action:@selector(unblockSelected)],
        [self button:@"SETTINGS" color:[UIColor colorWithRed:.20 green:.25 blue:.36 alpha:1] action:@selector(openSettings)]
    ]];actions.axis=UILayoutConstraintAxisHorizontal;actions.spacing=8;actions.distribution=UIStackViewDistributionFillEqually;actions.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:actions];
    self.table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.backgroundColor=UIColor.clearColor;self.table.separatorColor=[UIColor colorWithWhite:1 alpha:.08];self.table.dataSource=self;self.table.delegate=self;self.table.rowHeight=94;self.table.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.table];
    UIButton *scan=[self button:@"↻   SCAN NOW" color:self.accent action:@selector(scanNow)];[scan setTitleColor:[UIColor colorWithRed:.02 green:.05 blue:.1 alpha:1] forState:UIControlStateNormal];scan.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:scan];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [hero.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],[hero.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[hero.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[hero.heightAnchor constraintEqualToConstant:126],
        [brand.topAnchor constraintEqualToAnchor:hero.topAnchor constant:13],[brand.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:15],
        [sub.topAnchor constraintEqualToAnchor:brand.bottomAnchor constant:4],[sub.leadingAnchor constraintEqualToAnchor:brand.leadingAnchor],
        [self.total.topAnchor constraintEqualToAnchor:sub.bottomAnchor constant:8],[self.total.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:15],
        [totalCaption.leadingAnchor constraintEqualToAnchor:self.total.trailingAnchor constant:8],[totalCaption.centerYAnchor constraintEqualToAnchor:self.total.centerYAnchor],
        [self.risk.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-15],[self.risk.centerYAnchor constraintEqualToAnchor:self.total.centerYAnchor],
        [self.status.topAnchor constraintEqualToAnchor:hero.bottomAnchor constant:9],[self.status.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:3],
        [self.spinner.centerYAnchor constraintEqualToAnchor:self.status.centerYAnchor],[self.spinner.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [self.search.topAnchor constraintEqualToAnchor:self.status.bottomAnchor constant:4],[self.search.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:8],[self.search.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],[self.search.heightAnchor constraintEqualToConstant:46],
        [self.filter.topAnchor constraintEqualToAnchor:self.search.bottomAnchor constant:3],[self.filter.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[self.filter.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[self.filter.heightAnchor constraintEqualToConstant:30],
        [actions.topAnchor constraintEqualToAnchor:self.filter.bottomAnchor constant:9],[actions.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[actions.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[actions.heightAnchor constraintEqualToConstant:38],
        [self.table.topAnchor constraintEqualToAnchor:actions.bottomAnchor constant:8],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:10],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-10],
        [scan.topAnchor constraintEqualToAnchor:self.table.bottomAnchor constant:5],[scan.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],[scan.widthAnchor constraintEqualToConstant:160],[scan.heightAnchor constraintEqualToConstant:35],[scan.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-5]
    ]];
}
- (void)scanNow {
    if(self.scanning)return;self.scanning=YES;self.status.text=@"Scanning latest 1,000 SMS records…";[self.spinner startAnimating];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0), ^{
        NSArray *found=NOVAScan();
        dispatch_async(dispatch_get_main_queue(), ^{
            self.items=found;self.scanning=NO;[self.spinner stopAnimating];
            if(!found.count && ![[NSFileManager defaultManager] isReadableFileAtPath:@"/var/mobile/Library/SMS/sms.db"])
                self.status.text=@"SMS database unavailable · check jailbreak permissions";
            else self.status.text=[NSString stringWithFormat:@"Scan complete · %@ · auto-scan %@",[NSDateFormatter localizedStringFromDate:[NSDate date] dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle],([NOVAReadStore()[@"autoScan"] respondsToSelector:@selector(boolValue)]&&![NOVAReadStore()[@"autoScan"] boolValue])?@"OFF":@"ON"];
            NSInteger high=0;NSMutableArray *fresh=[NSMutableArray array];NSMutableDictionary *store=[NOVAReadStore() mutableCopy];NSMutableSet *seen=[NSMutableSet setWithArray:store[@"notified"]?:@[]];
            for(NOVAItem *it in found)if(it.score>=8){high++;NSString *key=[NSString stringWithFormat:@"%lu",(unsigned long)[[NSString stringWithFormat:@"%@|%@",it.sender,it.body] hash]];if(![seen containsObject:key]){[fresh addObject:it];[seen addObject:key];}}
            NSArray *saved=seen.allObjects;if(saved.count>500)saved=[saved subarrayWithRange:NSMakeRange(saved.count-500,500)];store[@"notified"]=saved;NOVAWriteStore(store);
            if(fresh.count){UILocalNotification *note=[UILocalNotification new];note.alertTitle=@"NOVA SMS Shield";note.alertBody=[NSString stringWithFormat:@"%lu new high-risk SMS detected. Open Messages to review.",(unsigned long)fresh.count];note.soundName=UILocalNotificationDefaultSoundName;note.applicationIconBadgeNumber=1;[[UIApplication sharedApplication] scheduleLocalNotification:note];}
            self.total.text=[NSString stringWithFormat:@"%lu",(unsigned long)found.count];self.risk.text=[NSString stringWithFormat:@"%ld HIGH RISK",(long)high];
            [self refreshList];
        });
    });
}
- (NSArray<NOVAItem *> *)filteredItems {
    NSString *q=self.search.text.lowercaseString?:@"";NSMutableArray *a=[NSMutableArray array];
    for(NOVAItem *it in self.items){
        BOOL isBlocked=[self.blocked containsObject:it.sender];
        if(self.filter.selectedSegmentIndex==1 && it.score<5)continue;
        if(self.filter.selectedSegmentIndex==2 && !isBlocked)continue;
        if(self.filter.selectedSegmentIndex!=2 && isBlocked)continue;
        if(q.length && ![it.sender.lowercaseString containsString:q] && ![it.body.lowercaseString containsString:q] && ![it.reason.lowercaseString containsString:q])continue;
        [a addObject:it];
    }return a;
}
- (void)refreshList {[self.table reloadData];}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {[self refreshList];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return [self filteredItems].count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    static NSString *rid=@"NOVA2";UITableViewCell *c=[t dequeueReusableCellWithIdentifier:rid];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:rid];
    NOVAItem *it=[self filteredItems][p.row];c.backgroundColor=self.panel;c.layer.cornerRadius=12;c.clipsToBounds=YES;c.selectionStyle=UITableViewCellSelectionStyleNone;
    BOOL chosen=[self.selected containsObject:it.sender];BOOL blocked=[self.blocked containsObject:it.sender];
    c.textLabel.text=[NSString stringWithFormat:@"%@   ·   %@%ld",it.sender,blocked?@"BLOCKED  /  ":@"RISK ",(long)it.score];
    c.textLabel.textColor=blocked?[UIColor colorWithRed:.35 green:.86 blue:.69 alpha:1]:(it.score>=8?[UIColor colorWithRed:1 green:.48 blue:.42 alpha:1]:UIColor.whiteColor);
    c.textLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    NSString *preview=[it.body stringByReplacingOccurrencesOfString:@"\n" withString:@" "];if(preview.length>92)preview=[[preview substringToIndex:92]stringByAppendingString:@"…"];
    c.detailTextLabel.text=[NSString stringWithFormat:@"%@\n%@",preview,it.reason];c.detailTextLabel.textColor=[UIColor colorWithWhite:.68 alpha:1];c.detailTextLabel.numberOfLines=2;c.detailTextLabel.font=[UIFont systemFontOfSize:10];
    c.accessoryType=chosen?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;c.tintColor=self.accent;return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    NOVAItem *it=[self filteredItems][p.row];if([self.selected containsObject:it.sender])[self.selected removeObject:it.sender];else[self.selected addObject:it.sender];[t reloadRowsAtIndexPaths:@[p] withRowAnimation:UITableViewRowAnimationFade];
}
- (void)saveBlocklist {NSMutableDictionary *d=[NOVAReadStore() mutableCopy];d[@"blocked"]=self.blocked.allObjects;NOVAWriteStore(d);}
- (void)showNotice:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"NOVA Shield" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)blockSelected {
    if(!self.selected.count){[self showNotice:@"Select one or more senders first."];return;}
    [self.blocked unionSet:self.selected];[self saveBlocklist];[self.selected removeAllObjects];[self refreshList];
    [self showNotice:@"Saved to NOVA's persistent local blocklist. This list is used by NOVA's dashboard only; it does not stop carrier delivery or delete the original SMS."];
}
- (void)unblockSelected {
    if(!self.selected.count){[self showNotice:@"Select one or more senders first."];return;}
    [self.blocked minusSet:self.selected];[self saveBlocklist];[self.selected removeAllObjects];[self refreshList];[self showNotice:@"Selected senders removed from NOVA's local blocklist."];
}
- (void)openSettings {
    NSDictionary *prefs=NOVAReadStore();BOOL enabled=[prefs[@"autoScan"] respondsToSelector:@selector(boolValue)]?[prefs[@"autoScan"] boolValue]:YES;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"NOVA Automation" message:@"Automatic scans run only while the Messages app is open. iOS does not allow this tweak to promise background scans while Messages is closed." preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:enabled?@"Turn Auto-Scan OFF":@"Turn Auto-Scan ON" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSMutableDictionary *d=[NOVAReadStore() mutableCopy];d[@"autoScan"]=@(!enabled);d[@"scanMinutes"]=@5;NOVAWriteStore(d);[self viewWillAppear:NO];[self showNotice:@"Automation preference saved. Reopen NOVA if the timer was not restarted."];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Scan every 2 minutes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSMutableDictionary *d=[NOVAReadStore() mutableCopy];d[@"autoScan"]=@YES;d[@"scanMinutes"]=@2;NOVAWriteStore(d);[self viewWillAppear:NO];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Scan every 5 minutes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSMutableDictionary *d=[NOVAReadStore() mutableCopy];d[@"autoScan"]=@YES;d[@"scanMinutes"]=@5;NOVAWriteStore(d);[self viewWillAppear:NO];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Scan every 15 minutes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSMutableDictionary *d=[NOVAReadStore() mutableCopy];d[@"autoScan"]=@YES;d[@"scanMinutes"]=@15;NOVAWriteStore(d);[self viewWillAppear:NO];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad)a.popoverPresentationController.sourceView=self.view;
    [self presentViewController:a animated:YES completion:nil];
}
@end

%hook CKConversationListController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UIViewController *vc=(UIViewController *)self;
    vc.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"NOVA" style:UIBarButtonItemStyleDone target:self action:@selector(nova_openShield)];
}
%new
- (void)nova_openShield {
    NOVAShieldController *vc=[NOVAShieldController new];
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:vc];
    nav.modalPresentationStyle=UIModalPresentationFullScreen;
    [(UIViewController *)self presentViewController:nav animated:YES completion:nil];
}
%end
