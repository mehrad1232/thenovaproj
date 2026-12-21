#import "ViewController.h"
#import <sqlite3.h>
#import <QuartzCore/QuartzCore.h>
#import <UserNotifications/UserNotifications.h>

@interface NOVAMessage : NSObject
@property(nonatomic,copy) NSString *sender;
@property(nonatomic,copy) NSString *body;
@property(nonatomic,copy) NSString *reason;
@property(nonatomic,assign) NSInteger score;
@end
@implementation NOVAMessage @end

@interface ViewController () <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property(nonatomic,strong) NSMutableArray<NOVAMessage *> *messages;
@property(nonatomic,strong) NSMutableArray<NOVAMessage *> *visible;
@property(nonatomic,strong) NSMutableSet<NSString *> *watchlist;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UISearchBar *search;
@property(nonatomic,strong) UISegmentedControl *filter;
@property(nonatomic,strong) UILabel *countLabel;
@property(nonatomic,strong) UILabel *highLabel;
@property(nonatomic,strong) UILabel *statusLabel;
@property(nonatomic,strong) UIActivityIndicatorView *spinner;
@property(nonatomic,strong) UIButton *scanButton;
@property(nonatomic,strong) NSTimer *autoTimer;
@property(nonatomic,assign) BOOL scanning;
@end

@implementation ViewController
- (UIColor *)bg{return [UIColor colorWithRed:.025 green:.035 blue:.065 alpha:1];}
- (UIColor *)panel{return [UIColor colorWithRed:.075 green:.095 blue:.145 alpha:1];}
- (UIColor *)blue{return [UIColor colorWithRed:.24 green:.68 blue:1 alpha:1];}
- (UIColor *)muted{return [UIColor colorWithWhite:.68 alpha:1];}
- (UILabel *)label:(NSString *)s size:(CGFloat)n color:(UIColor *)c bold:(BOOL)b{
    UILabel *v=[UILabel new];v.text=s;v.textColor=c;v.font=b?[UIFont boldSystemFontOfSize:n]:[UIFont systemFontOfSize:n];v.translatesAutoresizingMaskIntoConstraints=NO;return v;
}
- (UIButton *)button:(NSString *)s color:(UIColor *)c action:(SEL)a{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:s forState:UIControlStateNormal];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.titleLabel.font=[UIFont boldSystemFontOfSize:11];b.backgroundColor=c;b.layer.cornerRadius=12;[b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];b.translatesAutoresizingMaskIntoConstraints=NO;return b;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.title=@"NOVA SHIELD";self.view.backgroundColor=self.bg;
    self.messages=[NSMutableArray array];self.visible=[NSMutableArray array];
    self.watchlist=[NSMutableSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:@"NOVA.watchlist"]?:@[]];
    [self buildUI];[self scanMessages];
}
- (void)viewWillAppear:(BOOL)animated{
    [super viewWillAppear:animated];[self.autoTimer invalidate];
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    if([d boolForKey:@"NOVA.autoScan"]){NSInteger m=[d integerForKey:@"NOVA.scanMinutes"];if(m<1)m=5;self.autoTimer=[NSTimer scheduledTimerWithTimeInterval:m*60 target:self selector:@selector(scanMessages) userInfo:nil repeats:YES];}
}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];[self.autoTimer invalidate];self.autoTimer=nil;}
- (void)buildUI{
    self.navigationController.navigationBar.barStyle=UIBarStyleBlack;self.navigationController.navigationBar.tintColor=self.blue;
    UIView *hero=[UIView new];hero.backgroundColor=self.panel;hero.layer.cornerRadius=20;hero.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:hero];
    UILabel *brand=[self label:@"NOVA" size:27 color:UIColor.whiteColor bold:YES];
    UILabel *tag=[self label:@"SMS INTELLIGENCE  /  VERSION 3.0" size:10 color:self.blue bold:YES];
    UILabel *caption=[self label:@"SUSPICIOUS MESSAGES" size:9 color:self.muted bold:YES];
    self.countLabel=[self label:@"—" size:34 color:UIColor.whiteColor bold:YES];
    self.highLabel=[self label:@"HIGH RISK  —" size:11 color:[UIColor colorWithRed:1 green:.42 blue:.39 alpha:1] bold:YES];
    for(UIView *v in @[brand,tag,caption,self.countLabel,self.highLabel])[hero addSubview:v];
    self.statusLabel=[self label:@"Waiting for scan…" size:11 color:self.muted bold:NO];[self.view addSubview:self.statusLabel];
    self.spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];self.spinner.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.spinner];
    self.search=[[UISearchBar alloc]initWithFrame:CGRectMake(0,0,0,0)];self.search.delegate=self;self.search.placeholder=@"Search sender or message";self.search.barStyle=UIBarStyleBlack;self.search.translucent=NO;self.search.backgroundImage=[UIImage new];self.search.backgroundColor=self.bg;self.search.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.search];
    self.filter=[[UISegmentedControl alloc]initWithItems:@[@"ALL",@"HIGH RISK",@"WATCHLIST"]];self.filter.selectedSegmentIndex=0;self.filter.translatesAutoresizingMaskIntoConstraints=NO;[self.filter addTarget:self action:@selector(applyFilter) forControlEvents:UIControlEventValueChanged];[self.view addSubview:self.filter];
    UIButton *info=[self button:@"WATCHLIST INFO" color:[UIColor colorWithRed:.36 green:.28 blue:.72 alpha:1] action:@selector(watchInfo)];
    UIButton *clear=[self button:@"CLEAR LIST" color:[UIColor colorWithRed:.13 green:.43 blue:.38 alpha:1] action:@selector(clearWatchlist)];
    UIButton *settings=[self button:@"SETTINGS" color:[UIColor colorWithRed:.18 green:.23 blue:.34 alpha:1] action:@selector(openSettings)];
    UIStackView *bar=[[UIStackView alloc]initWithArrangedSubviews:@[info,clear,settings]];bar.axis=UILayoutConstraintAxisHorizontal;bar.spacing=7;bar.distribution=UIStackViewDistributionFillEqually;bar.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:bar];
    self.table=[[UITableView alloc]initWithFrame:CGRectMake(0,0,0,0) style:UITableViewStylePlain];self.table.backgroundColor=UIColor.clearColor;self.table.separatorColor=[UIColor colorWithWhite:1 alpha:.08];self.table.dataSource=self;self.table.delegate=self;self.table.rowHeight=88;self.table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;self.table.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.table];
    self.scanButton=[self button:@"↻   SCAN MESSAGES" color:self.blue action:@selector(scanMessages)];[self.scanButton setTitleColor:[UIColor colorWithRed:.02 green:.05 blue:.09 alpha:1] forState:UIControlStateNormal];[self.view addSubview:self.scanButton];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [hero.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],[hero.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[hero.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[hero.heightAnchor constraintEqualToConstant:142],
        [brand.topAnchor constraintEqualToAnchor:hero.topAnchor constant:14],[brand.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:16],
        [tag.topAnchor constraintEqualToAnchor:brand.bottomAnchor constant:1],[tag.leadingAnchor constraintEqualToAnchor:brand.leadingAnchor],
        [caption.topAnchor constraintEqualToAnchor:tag.bottomAnchor constant:13],[caption.leadingAnchor constraintEqualToAnchor:brand.leadingAnchor],
        [self.countLabel.topAnchor constraintEqualToAnchor:caption.bottomAnchor],[self.countLabel.leadingAnchor constraintEqualToAnchor:brand.leadingAnchor],
        [self.highLabel.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-16],[self.highLabel.centerYAnchor constraintEqualToAnchor:self.countLabel.centerYAnchor],
        [self.statusLabel.topAnchor constraintEqualToAnchor:hero.bottomAnchor constant:10],[self.statusLabel.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:3],
        [self.spinner.centerYAnchor constraintEqualToAnchor:self.statusLabel.centerYAnchor],[self.spinner.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [self.search.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:3],[self.search.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:7],[self.search.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-7],[self.search.heightAnchor constraintEqualToConstant:46],
        [self.filter.topAnchor constraintEqualToAnchor:self.search.bottomAnchor constant:2],[self.filter.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[self.filter.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[self.filter.heightAnchor constraintEqualToConstant:31],
        [bar.topAnchor constraintEqualToAnchor:self.filter.bottomAnchor constant:9],[bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],[bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],[bar.heightAnchor constraintEqualToConstant:38],
        [self.table.topAnchor constraintEqualToAnchor:bar.bottomAnchor constant:8],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:10],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-10],
        [self.scanButton.topAnchor constraintEqualToAnchor:self.table.bottomAnchor constant:5],[self.scanButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],[self.scanButton.widthAnchor constraintEqualToConstant:190],[self.scanButton.heightAnchor constraintEqualToConstant:38],[self.scanButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-5]
    ]];
}
- (NSString *)normalize:(NSString *)text{
    NSMutableString *s=[(text?:@"").lowercaseString mutableCopy];
    NSDictionary *digits=@{@"۰":@"0",@"۱":@"1",@"۲":@"2",@"۳":@"3",@"۴":@"4",@"۵":@"5",@"۶":@"6",@"۷":@"7",@"۸":@"8",@"۹":@"9",@"٠":@"0",@"١":@"1",@"٢":@"2",@"٣":@"3",@"٤":@"4",@"٥":@"5",@"٦":@"6",@"٧":@"7",@"٨":@"8",@"٩":@"9"};
    [digits enumerateKeysAndObjectsUsingBlock:^(NSString *k,NSString *v,BOOL *stop){[s replaceOccurrencesOfString:k withString:v options:0 range:NSMakeRange(0,s.length)];}];
    [s replaceOccurrencesOfString:@"ي" withString:@"ی" options:0 range:NSMakeRange(0,s.length)];[s replaceOccurrencesOfString:@"ك" withString:@"ک" options:0 range:NSMakeRange(0,s.length)];return s;
}
- (NSInteger)score:(NSString *)body reason:(NSString **)reason{
    NSString *s=[self normalize:body];NSInteger p=0;NSMutableArray *why=[NSMutableArray array];
    NSArray *strong=@[@"حساب شما مسدود",@"اطلاعات بانکی",@"رمز پویا را ارسال",@"پرداخت فوری",@"جایزه نقدی",@"برنده شدید",@"کلیک کنید",@"تایید حساب",@"برداشت غیرمجاز",@"claim your prize",@"verify your account",@"account suspended",@"urgent payment",@"you won"];
    NSArray *medium=@[@"جایزه",@"برنده",@"تخفیف",@"رایگان",@"هدیه",@"وام فوری",@"سود تضمینی",@"درآمد میلیونی",@"فروش ویژه",@"شارژ رایگان",@"کد تخفیف",@"winner",@"prize",@"discount",@"bonus",@"free gift",@"cashback",@"unsubscribe"];
    for(NSString *w in strong)if([s containsString:w]){p+=4;[why addObject:w];}
    for(NSString *w in medium)if([s containsString:w]){p+=2;[why addObject:w];}
    NSRegularExpression *url=[NSRegularExpression regularExpressionWithPattern:@"(https?://|www\\.)[^\\s]+" options:NSRegularExpressionCaseInsensitive error:nil];
    if([url numberOfMatchesInString:s options:0 range:NSMakeRange(0,s.length)]){p+=2;[why addObject:@"Link detected"];}
    for(NSString *host in @[@"bit.ly",@"tinyurl",@"t.co",@"goo.gl",@"rb.gy",@"cutt.ly"])if([s containsString:host]){p+=3;[why addObject:@"URL shortener"];break;}
    NSInteger money=0;for(NSString *w in @[@"تومان",@"ریال",@"کارت به کارت",@"شماره کارت",@"cvv2",@"واریز",@"bank account",@"wire transfer"])if([s containsString:w])money++;
    if(money>=2){p+=3;[why addObject:@"Financial request"];}
    BOOL otp=[s containsString:@"کد تایید"]||[s containsString:@"کد تأیید"]||[s containsString:@"verification code"];if(otp&&p<5)p=MAX(0,p-2);
    if(reason)*reason=why.count?[why componentsJoinedByString:@" · "]:@"No strong signal";return MIN(p,20);
}
- (NSArray<NOVAMessage *> *)readDatabase:(NSString **)error{
    NSMutableArray *items=[NSMutableArray array];sqlite3 *db=NULL;int rc=sqlite3_open_v2("/var/mobile/Library/SMS/sms.db",&db,SQLITE_OPEN_READONLY|SQLITE_OPEN_NOMUTEX,NULL);
    if(rc!=SQLITE_OK){if(error)*error=db?[NSString stringWithUTF8String:sqlite3_errmsg(db)]:@"Database unavailable";if(db)sqlite3_close(db);return items;}
    const char *sql="SELECT COALESCE(h.id,'Unknown'),COALESCE(m.text,'') FROM message m LEFT JOIN handle h ON m.handle_id=h.ROWID WHERE m.text IS NOT NULL AND m.text!='' ORDER BY m.date DESC LIMIT 1000";
    sqlite3_stmt *st=NULL;rc=sqlite3_prepare_v2(db,sql,-1,&st,NULL);if(rc!=SQLITE_OK){if(error)*error=[NSString stringWithUTF8String:sqlite3_errmsg(db)];sqlite3_close(db);return items;}
    while(sqlite3_step(st)==SQLITE_ROW){const unsigned char *a=sqlite3_column_text(st,0),*b=sqlite3_column_text(st,1);NOVAMessage *m=[NOVAMessage new];m.sender=a?[NSString stringWithUTF8String:(const char *)a]:@"Unknown";m.body=b?[NSString stringWithUTF8String:(const char *)b]:@"";NSString *why=nil;m.score=[self score:m.body reason:&why];m.reason=why;if(m.score>=2)[items addObject:m];}
    sqlite3_finalize(st);sqlite3_close(db);return items;
}
- (void)scanMessages{
    if(self.scanning)return;self.scanning=YES;self.statusLabel.text=@"SCANNING UP TO 1,000 RECORDS…";self.scanButton.enabled=NO;self.scanButton.alpha=.55;[self.spinner startAnimating];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSString *err=nil;NSArray *found=[self readDatabase:&err];dispatch_async(dispatch_get_main_queue(),^{
        self.scanning=NO;self.scanButton.enabled=YES;self.scanButton.alpha=1;[self.spinner stopAnimating];[self.messages removeAllObjects];[self.messages addObjectsFromArray:found];
        NSInteger high=0;NSMutableArray *fresh=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:@"NOVA.notified"]?:@[]];
        for(NOVAMessage *m in found)if(m.score>=8){high++;NSString *key=[NSString stringWithFormat:@"%lu",(unsigned long)[[NSString stringWithFormat:@"%@|%@",m.sender,m.body] hash]];if(![seen containsObject:key]){[fresh addObject:m];[seen addObject:key];}}
        NSArray *keys=seen.allObjects;if(keys.count>500)keys=[keys subarrayWithRange:NSMakeRange(keys.count-500,500)];[NSUserDefaults.standardUserDefaults setObject:keys forKey:@"NOVA.notified"];
        if(fresh.count){UNMutableNotificationContent *n=[UNMutableNotificationContent new];n.title=@"NOVA detected suspicious SMS";n.body=[NSString stringWithFormat:@"%lu new high-risk message(s). Tap to review.",(unsigned long)fresh.count];n.sound=[UNNotificationSound defaultSound];UNTimeIntervalNotificationTrigger *t=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:1 repeats:NO];UNNotificationRequest *r=[UNNotificationRequest requestWithIdentifier:[NSString stringWithFormat:@"nova-risk-%lu",(unsigned long)[NSDate date].timeIntervalSince1970] content:n trigger:t];[[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:r withCompletionHandler:nil];}
        self.countLabel.text=[NSString stringWithFormat:@"%lu",(unsigned long)found.count];self.highLabel.text=[NSString stringWithFormat:@"HIGH RISK  %ld",(long)high];
        self.statusLabel.text=err?@"DATABASE LOCKED · INSTALL THE JAILBREAK TWEAK":[NSString stringWithFormat:@"SCAN COMPLETE · %@",[NSDateFormatter localizedStringFromDate:[NSDate date] dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle]];[self applyFilter];
    });});
}
- (void)applyFilter{
    [self.visible removeAllObjects];NSString *q=self.search.text.lowercaseString?:@"";
    for(NOVAMessage *m in self.messages){BOOL watch=[self.watchlist containsObject:m.sender];if(self.filter.selectedSegmentIndex==1&&m.score<8)continue;if(self.filter.selectedSegmentIndex==2&&!watch)continue;if(self.filter.selectedSegmentIndex!=2&&watch)continue;if(q.length&&![m.sender.lowercaseString containsString:q]&&![m.body.lowercaseString containsString:q]&&![m.reason.lowercaseString containsString:q])continue;[self.visible addObject:m];}[self.table reloadData];
}
- (void)searchBar:(UISearchBar *)s textDidChange:(NSString *)t{[self applyFilter];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return self.visible.count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
    static NSString *rid=@"NOVA3";UITableViewCell *c=[t dequeueReusableCellWithIdentifier:rid];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:rid];NOVAMessage *m=self.visible[p.row];BOOL w=[self.watchlist containsObject:m.sender];c.backgroundColor=self.panel;c.selectionStyle=UITableViewCellSelectionStyleNone;c.textLabel.text=[NSString stringWithFormat:@"%@ · %@%ld",m.sender,w?@"WATCH / ":@"RISK ",(long)m.score];c.textLabel.textColor=m.score>=8?[UIColor colorWithRed:1 green:.46 blue:.42 alpha:1]:UIColor.whiteColor;c.textLabel.font=[UIFont boldSystemFontOfSize:13];NSString *body=[m.body stringByReplacingOccurrencesOfString:@"\n" withString:@" "];if(body.length>85)body=[[body substringToIndex:85]stringByAppendingString:@"…"];c.detailTextLabel.text=[NSString stringWithFormat:@"%@\n%@",body,m.reason];c.detailTextLabel.textColor=self.muted;c.detailTextLabel.numberOfLines=2;c.detailTextLabel.font=[UIFont systemFontOfSize:10];c.accessoryType=w?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;c.tintColor=self.blue;return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
    NOVAMessage *m=self.visible[p.row];BOOL w=[self.watchlist containsObject:m.sender];UIAlertController *a=[UIAlertController alertControllerWithTitle:m.sender message:[NSString stringWithFormat:@"Risk %ld/20\n%@\n\n%@",(long)m.score,m.reason,m.body] preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:w?@"Remove from watchlist":@"Add sender to watchlist" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){if(w)[self.watchlist removeObject:m.sender];else[self.watchlist addObject:m.sender];[NSUserDefaults.standardUserDefaults setObject:self.watchlist.allObjects forKey:@"NOVA.watchlist"];[self applyFilter];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];if(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad)a.popoverPresentationController.sourceView=self.view;[self presentViewController:a animated:YES completion:nil];
}
- (void)watchInfo{[self alert:@"Tap any message and choose Add sender to watchlist. This is NOVA's local list; it does not block carrier delivery."];}
- (void)clearWatchlist{[self.watchlist removeAllObjects];[NSUserDefaults.standardUserDefaults setObject:@[] forKey:@"NOVA.watchlist"];[self applyFilter];[self alert:@"Watchlist cleared."];}
- (void)alert:(NSString *)s{UIAlertController *a=[UIAlertController alertControllerWithTitle:@"NOVA SHIELD" message:s preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];}
- (void)openSettings{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Automation" message:@"Auto-scan runs only while NOVA remains active. iOS may suspend it after closing." preferredStyle:UIAlertControllerStyleActionSheet];__weak typeof(self) weak=self;
    for(NSNumber *n in @[@2,@5,@15])[a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Auto-scan every %@ minutes",n] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"NOVA.autoScan"];[NSUserDefaults.standardUserDefaults setInteger:n.integerValue forKey:@"NOVA.scanMinutes"];[weak viewWillAppear:NO];[weak alert:@"Auto-scan preference saved."];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Turn auto-scan off" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"NOVA.autoScan"];[weak.autoTimer invalidate];weak.autoTimer=nil;}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];if(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad)a.popoverPresentationController.sourceView=self.view;[self presentViewController:a animated:YES completion:nil];
}
@end
