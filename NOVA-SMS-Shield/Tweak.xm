#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <sqlite3.h>

static NSString * const kNOVAStore = @"/var/mobile/Library/Preferences/com.nova.smsshield.plist";
static NSDictionary *NOVAStoreRead(void) { return [NSDictionary dictionaryWithContentsOfFile:kNOVAStore] ?: @{}; }
static void NOVAStoreWrite(NSDictionary *d) { [d writeToFile:kNOVAStore atomically:YES]; }

static NSInteger NOVAScore(NSString *body) {
    if (!body.length) return 0;
    NSString *s = body.lowercaseString;
    NSArray *words = @[@"تخفیف",@"فروش ویژه",@"جایزه",@"برنده",@"بلک فرایدی",@"black friday",@"discount",@"sale",@"offer",@"winner",@"free",@"خرید",@"اعتبار هدیه",@"٪",@"%"];
    NSArray *emojis = @[@"🎁",@"💰",@"🔥",@"💥",@"🎉",@"🤑",@"📣",@"⭐",@"🚨",@"💸"];
    NSInteger score = 0, emojiCount = 0;
    for (NSString *w in words) if ([s containsString:w.lowercaseString]) score += 2;
    for (NSString *e in emojis) if ([s containsString:e]) { score++; emojiCount++; }
    if (emojiCount >= 3) score += 2;
    if ([s rangeOfString:@"[0-9]{1,3}\\s*%" options:NSRegularExpressionSearch].location != NSNotFound) score += 2;
    if ([s rangeOfString:@"https?://" options:NSRegularExpressionSearch].location != NSNotFound) score++;
    return score;
}

@interface NOVASMSItem : NSObject
@property(nonatomic,copy) NSString *sender;
@property(nonatomic,copy) NSString *body;
@property(nonatomic,assign) NSInteger score;
@end
@implementation NOVASMSItem @end

static NSArray<NOVASMSItem *> *NOVAScanMessages(void) {
    NSMutableArray *items = [NSMutableArray array];
    sqlite3 *db = NULL;
    if (sqlite3_open_v2("/var/mobile/Library/SMS/sms.db",&db,SQLITE_OPEN_READONLY,NULL) != SQLITE_OK) { if(db)sqlite3_close(db); return items; }
    const char *sql = "SELECT COALESCE(handle.id,'Unknown'), COALESCE(message.text,'') FROM message LEFT JOIN handle ON message.handle_id=handle.ROWID WHERE message.text IS NOT NULL ORDER BY message.date DESC LIMIT 500";
    sqlite3_stmt *stmt = NULL;
    if (sqlite3_prepare_v2(db,sql,-1,&stmt,NULL)==SQLITE_OK) {
        while(sqlite3_step(stmt)==SQLITE_ROW) {
            const unsigned char *a=sqlite3_column_text(stmt,0), *b=sqlite3_column_text(stmt,1);
            NSString *sender=a?[NSString stringWithUTF8String:(const char *)a]:@"Unknown";
            NSString *body=b?[NSString stringWithUTF8String:(const char *)b]:@"";
            NSInteger score=NOVAScore(body);
            if(score>=3) { NOVASMSItem *it=[NOVASMSItem new]; it.sender=sender; it.body=body; it.score=score; [items addObject:it]; }
        }
    }
    if(stmt)sqlite3_finalize(stmt); sqlite3_close(db); return items;
}

@interface NOVAShieldController : UIViewController <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) NSArray<NOVASMSItem *> *items;
@property(nonatomic,strong) NSMutableSet<NSString *> *selected;
@property(nonatomic,strong) NSMutableSet<NSString *> *blocked;
@property(nonatomic,strong) UILabel *countLabel;
@end

@implementation NOVAShieldController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"NOVA Shield";
    self.view.backgroundColor=[UIColor colorWithRed:.055 green:.067 blue:.11 alpha:1];
    self.selected=[NSMutableSet set];
    self.blocked=[NSMutableSet setWithArray:NOVAStoreRead()[@"blocked"] ?: @[]];
    self.items=NOVAScanMessages();
    [self buildUI];
}
- (UIButton *)pill:(NSString *)title color:(UIColor *)color action:(SEL)action {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal]; [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold]; b.backgroundColor=color;
    b.layer.cornerRadius=19; [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside]; return b;
}
- (void)buildUI {
    UILabel *heading=[UILabel new]; heading.text=@"Your messages, protected."; heading.textColor=UIColor.whiteColor;
    heading.font=[UIFont systemFontOfSize:20 weight:UIFontWeightBold]; heading.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:heading];
    self.countLabel=[UILabel new]; self.countLabel.text=[NSString stringWithFormat:@"%lu promotional messages found",(unsigned long)self.items.count];
    self.countLabel.textColor=[UIColor colorWithRed:.45 green:.9 blue:.75 alpha:1]; self.countLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.countLabel.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:self.countLabel];
    UIStackView *actions=[[UIStackView alloc] initWithArrangedSubviews:@[
      [self pill:@"Block selected" color:[UIColor colorWithRed:.38 green:.34 blue:.88 alpha:1] action:@selector(blockSelected)],
      [self pill:@"Unblock" color:[UIColor colorWithRed:.16 green:.55 blue:.48 alpha:1] action:@selector(unblockSelected)],
      [self pill:@"Remove" color:[UIColor colorWithRed:.62 green:.27 blue:.35 alpha:1] action:@selector(removeSelected)]
    ]];
    actions.axis=UILayoutConstraintAxisHorizontal; actions.spacing=7; actions.distribution=UIStackViewDistributionFillEqually;
    actions.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:actions];
    self.table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.backgroundColor=UIColor.clearColor; self.table.separatorColor=[UIColor colorWithWhite:1 alpha:.08];
    self.table.dataSource=self; self.table.delegate=self; self.table.rowHeight=UITableViewAutomaticDimension; self.table.estimatedRowHeight=88;
    self.table.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:self.table];
    UIButton *refresh=[self pill:@"↻  Scan again" color:[UIColor colorWithRed:.22 green:.28 blue:.43 alpha:1] action:@selector(scanAgain)];
    refresh.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:refresh];
    [NSLayoutConstraint activateConstraints:@[
      [heading.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:18],
      [heading.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
      [self.countLabel.topAnchor constraintEqualToAnchor:heading.bottomAnchor constant:7],
      [self.countLabel.leadingAnchor constraintEqualToAnchor:heading.leadingAnchor],
      [actions.topAnchor constraintEqualToAnchor:self.countLabel.bottomAnchor constant:16],
      [actions.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:15],
      [actions.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-15],
      [actions.heightAnchor constraintEqualToConstant:39],
      [self.table.topAnchor constraintEqualToAnchor:actions.bottomAnchor constant:12],
      [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
      [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
      [refresh.topAnchor constraintEqualToAnchor:self.table.bottomAnchor constant:7],
      [refresh.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
      [refresh.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-8],
      [refresh.heightAnchor constraintEqualToConstant:34], [refresh.widthAnchor constraintEqualToConstant:150]
    ]];
}
- (void)scanAgain { self.items=NOVAScanMessages(); self.countLabel.text=[NSString stringWithFormat:@"%lu promotional messages found",(unsigned long)self.items.count]; [self.table reloadData]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.items.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    static NSString *rid=@"NOVAItem"; UITableViewCell *c=[t dequeueReusableCellWithIdentifier:rid];
    if(!c)c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:rid];
    NOVASMSItem *it=self.items[p.row]; c.backgroundColor=[UIColor colorWithRed:.10 green:.12 blue:.19 alpha:1];
    c.layer.cornerRadius=12; c.clipsToBounds=YES; c.textLabel.text=[NSString stringWithFormat:@"%@  ·  Score %ld",it.sender,(long)it.score];
    c.textLabel.textColor=UIColor.whiteColor; c.textLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    c.detailTextLabel.text=it.body; c.detailTextLabel.textColor=[UIColor colorWithWhite:.72 alpha:1]; c.detailTextLabel.numberOfLines=2;
    c.accessoryType=[self.selected containsObject:it.sender]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;
    c.tintColor=[UIColor colorWithRed:.48 green:.82 blue:.98 alpha:1]; c.selectionStyle=UITableViewCellSelectionStyleNone; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    NSString *sender=self.items[p.row].sender;
    if([self.selected containsObject:sender])[self.selected removeObject:sender]; else [self.selected addObject:sender];
    [t reloadRowsAtIndexPaths:@[p] withRowAnimation:UITableViewRowAnimationFade];
}
- (void)saveBlocked { NOVAStoreWrite(@{@"blocked":self.blocked.allObjects}); }
- (void)notice:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"NOVA Shield" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)blockSelected {
    if(!self.selected.count){[self notice:@"Select at least one sender first."];return;}
    [self.blocked unionSet:self.selected]; [self saveBlocked]; [self.selected removeAllObjects]; [self.table reloadData];
    [self notice:@"Added to NOVA's local block list. This does not block carrier delivery or remove messages from iOS."];
}
- (void)unblockSelected {
    if(!self.selected.count){[self notice:@"Select at least one sender first."];return;}
    [self.blocked minusSet:self.selected]; [self saveBlocked]; [self.selected removeAllObjects]; [self.table reloadData];
    [self notice:@"Removed from NOVA's local block list."];
}
- (void)removeSelected {
    if(!self.selected.count){[self notice:@"Select at least one sender first."];return;}
    NSMutableArray *left=[NSMutableArray array]; for(NOVASMSItem *it in self.items)if(![self.selected containsObject:it.sender])[left addObject:it];
    self.items=left; [self.selected removeAllObjects]; [self.table reloadData];
    self.countLabel.text=[NSString stringWithFormat:@"%lu promotional messages found",(unsigned long)self.items.count];
    [self notice:@"Removed from this results list only. Original SMS messages were not deleted."];
}
@end

%hook CKConversationListController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UIViewController *controller = (UIViewController *)self;
    controller.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"NOVA" style:UIBarButtonItemStyleDone target:self action:@selector(nova_openShield)];
}
%new
- (void)nova_openShield {
    NOVAShieldController *vc=[NOVAShieldController new];
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle=UIModalPresentationFullScreen;
    [(UIViewController *)self presentViewController:nav animated:YES completion:nil];
}
%end
