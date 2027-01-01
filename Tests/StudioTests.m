#define main paperwash_app_main
#import "../Sources/main.m"
#undef main

@interface TestStudio : AppDelegate
@end
@implementation TestStudio
- (void)saveProfile {}
- (void)applyAppearance {}
- (void)publishWebsitePolicy {}
- (void)buildStudio {}
- (void)updateLiveUI {}
- (void)updateAppearanceControls {}
@end
static void Check(BOOL condition, NSString *message){if(!condition){NSLog(@"FAIL: %@",message);exit(1);}}
int main(){@autoreleasepool{
    Check(PWValidTime(@"00:00")&&PWValidTime(@"23:59")&&!PWValidTime(@"9:00")&&!PWValidTime(@"24:00"),@"time validation");
    NSDateComponents *components=[NSDateComponents new];components.year=2026;components.month=1;components.day=15;components.hour=23;components.minute=30;
    NSDate *late=[NSCalendar.currentCalendar dateFromComponents:components];
    Check(PWTimeMatches(@"22:00",@"06:00",late)&&!PWTimeMatches(@"09:00",@"17:00",late),@"overnight schedule");NSDate *end=PWTimeWindowEnd(@"22:00",@"06:00",late);Check(end&&[end timeIntervalSinceDate:late]>6*3600,@"overnight restriction end");
    Check([PWNormalizeDomains(@"https://google.com/search, *.example.org\nGOOGLE.COM\ninvalid") isEqual:@[@"google.com",@"example.org"]],@"deduplicated domain parsing");
    NSArray *allowed=@[@{@"id":@"chrome",@"name":@"Chrome"}];
    Check(!PWAppBlocked(2,allowed,@"chrome")&&PWAppBlocked(2,allowed,@"game")&&PWAppBlocked(1,allowed,@"chrome")&&!PWAppBlocked(2,@[],@"game"),@"app allow and block lists");
    WorkspaceData *data=[WorkspaceData new];NSMutableDictionary *study=PWWorkspace(@"Study",@"book",0,YES),*creative=PWWorkspace(@"Creative",@"sparkle",1,NO);data.workspaces=[@[study,creative] mutableCopy];data.selectedID=study[@"id"];data.activity=[NSMutableDictionary dictionary];data.limitUsage=[NSMutableDictionary dictionary];data.limits=[NSMutableArray array];data.tracking=YES;
    NSMutableDictionary *day=[data today];day[@"apps"]=@{@"game":@{@"seconds":@1800,@"name":@"Game"}};[data.limits addObject:[@{@"id":@"game",@"name":@"Game",@"minutes":@30} mutableCopy]];Check([data appOverLimit:@"game"],@"daily app limit");data.tracking=NO;Check([data appOverLimit:@"game"],@"insights opt-out does not disable daily limits");[data preserveLimitUsageForApp:@"game"];[data.activity removeAllObjects];Check([data appOverLimit:@"game"],@"clearing activity does not erase the daily limit ledger");
    TestStudio *studio=[TestStudio new];studio.data=data;study[@"appMode"]=@2;study[@"apps"]=allowed;studio.focusPhase=1;studio.focusEnd=[NSDate dateWithTimeIntervalSinceNow:100];
    Check(![studio shouldBlock:@"chrome"]&&[studio shouldBlock:@"game"],@"active workspace rules");studio.appLockActive=YES;studio.lockedApp=@{@"id":@"chrome"};Check(![studio shouldBlock:@"chrome"]&&[studio shouldBlock:@"editor"],@"single-app lock");studio.appLockActive=NO;[data grantGrace:@"app:game" date:NSDate.date];Check(![studio shouldBlock:@"game"],@"authenticated grace temporarily releases a restricted app");Check(![data canGrantGrace:@"app:game" date:NSDate.date],@"five-minute extension limited to once per day");[data.graceExpiry removeAllObjects];
    study[@"strict"]=@YES;study[@"cooldown"]=@30;Check(![studio canEndFocus]&&studio.cooldownUntil.timeIntervalSinceNow>0,@"strict cooldown begins");studio.cooldownUntil=[NSDate dateWithTimeIntervalSinceNow:-1];Check([studio canEndFocus],@"strict cooldown expires");
    study[@"breakMinutes"]=@5;studio.focusEnd=[NSDate dateWithTimeIntervalSinceNow:-1];[studio advanceFocus];Check(studio.focusPhase==2&&studio.focusEnd.timeIntervalSinceNow>0,@"focus transitions into break");studio.focusEnd=[NSDate dateWithTimeIntervalSinceNow:-1];[studio advanceFocus];Check(studio.focusPhase==0,@"break completes");
    studio.paperRequested=YES;[studio temporaryColor:nil];Check(studio.pauseUntil.timeIntervalSinceNow>25,@"30-second true-color pause");[studio temporaryColor:nil];Check(studio.pauseUntil==nil,@"resume true-color pause");
    [studio switchWorkspace:creative[@"id"] manual:YES];Check([data.selectedID isEqualToString:creative[@"id"]]&&!studio.paperRequested,@"workspace switches appearance and selected ID");
    NSMutableDictionary *tones=[PWDefaultToneSchedule() mutableCopy];tones[@"enabled"]=@YES;Check([PWToneSchedulePeriod(tones,late)[@"mode"] isEqual:@"ember"],@"night tone schedule");
    Check([PWToneAppearance(@"red")[@"blueCut"] doubleValue]==1&&[PWToneIDs() count]==6,@"display modes");
    data.siteLimits=[@[[ @{@"domain":@"example.org",@"minutes":@2,@"enabled":@YES} mutableCopy]] mutableCopy];
    [data recordSiteHost:@"www.example.org" seconds:120 date:late];Check([data secondsForSite:@"example.org" date:late]==120,@"site counters aggregate subdomains");
    Check([[data restrictionForSite:@"www.example.org" date:late][@"reason"] isEqual:@"Daily website limit reached"],@"site budget enforcement");
    Check([data blockedSitePolicy:late][@"example.org"]!=nil,@"native browser policy contains reached limits");
    [data grantGrace:@"site:example.org" date:late];Check(![data restrictionForSite:@"www.example.org" date:late]&&![data canGrantGrace:@"site:example.org" date:late],@"daily website grace covers subdomains");
    data.windDown=[@{@"enabled":@YES,@"start":@"22:00",@"end":@"06:00",@"apps":@[@{@"id":@"nightapp"}],@"domains":@[@"night.example"]} mutableCopy];
    Check([[data restrictionForApp:@"nightapp" date:late][@"reason"] isEqual:@"Evening wind-down"]&&[data restrictionForSite:@"night.example" date:late]!=nil,@"wind-down app and website restrictions");
    [data.limits addObject:[@{@"id":@"always",@"alwaysBlocked":@YES} mutableCopy]];Check([data restrictionForApp:@"always" date:late]!=nil,@"all-day app restriction");
    Check([[data protectedRules][@"siteLimits"] count]==1,@"protected rules include website allowances");
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    PWSetInterfaceMode(PWInterfaceLight);
    NSView *surface=[[NSView alloc]initWithFrame:NSMakeRect(0,0,60,60)];PWStyleSurface(surface,PWCanvas(),8,PWLine());
    Check(CGColorGetComponents(surface.layer.backgroundColor)[0]>.9,@"light surface");
    PWSetInterfaceMode(PWInterfaceDark);PWRefreshTheme(surface);
    Check(PWIsDark()&&CGColorGetComponents(surface.layer.backgroundColor)[0]<.2,@"dark surface refresh");
    [PWInterfaceAppearance() performAsCurrentDrawingAppearance:^{
        Check([[PWInk() colorUsingColorSpace:NSColorSpace.sRGBColorSpace] redComponent]>.8,@"dark readable text");
        Check([[PWOnInk() colorUsingColorSpace:NSColorSpace.sRGBColorSpace] redComponent]<.2,@"dark selected control contrast");
    }];
    studio.demoMode=YES;studio.desk=[[PWDeskTools alloc]initWithDemo:YES];studio.guidedMinutes=25;
    studio.lockedApp=@{@"id":@"chrome",@"name":@"Chrome",@"path":@"/Applications/Google Chrome.app"};
    [studio buildQuickControls];
    Check(studio.quickToneButtons.count==6&&studio.quickFocusPresets.count==4&&studio.quickThemeButtons.count==3,@"menu bar controls");
    Check(studio.quickWorkspaceChoice.numberOfItems==2&&[studio.quickWorkspaceChoice.selectedItem.representedObject isEqual:creative[@"id"]],@"menu bar workspace state");
    [studio.quickWorkspaceChoice selectItemAtIndex:0];[studio quickWorkspaceChanged:studio.quickWorkspaceChoice];
    Check([data.selectedID isEqual:study[@"id"]]&&studio.paperRequested,@"menu bar workspace switch");
    [studio toneButtonChanged:studio.quickToneButtons[2]];Check(studio.paperRequested&&[studio.profile[@"toneMode"] isEqual:@"dusk"],@"menu bar tone selection uses workspace appearance");
    [studio toneButtonChanged:studio.quickToneButtons[1]];Check(!studio.paperRequested,@"menu bar true color disables the filter");
    [studio toneButtonChanged:studio.quickToneButtons[0]];
    [studio.quickLockDurationChoice selectItemAtIndex:2];[studio quickLockDurationChanged:studio.quickLockDurationChoice];
    Check(studio.guidedMinutes==45,@"menu bar App Lock duration");
    [studio quickFocusPresetChanged:studio.quickFocusPresets[2]];[studio quickFocusPressed:nil];
    Check(studio.focusPhase==1&&studio.focusEnd.timeIntervalSinceNow>2690&&[studio shouldBlock:@"editor"],@"menu bar preset starts actual focus rules");
    [studio quickFocusPressed:nil];[studio refreshQuickMenu];
    Check(studio.focusPhase==1&&!studio.quickFocusButton.enabled&&studio.cooldownUntil.timeIntervalSinceNow>0,@"menu bar preserves strict cooldown");
    studio.cooldownUntil=[NSDate dateWithTimeIntervalSinceNow:-1];[studio quickFocusPressed:nil];
    Check(studio.focusPhase==0,@"menu bar ends real focus session after cooldown");
    studio.quickFineTune=YES;[studio buildQuickControls];Check(studio.quickSliders.count==4,@"menu bar filter adjustments");
    studio.quickSliders[0].doubleValue=.44;[studio quickSliderChanged:studio.quickSliders[0]];
    Check(fabs([studio.profile[@"appearance"][@"warmth"] doubleValue]-.44)<.001,@"menu bar slider saves the active workspace");
    PWSetInterfaceMode(PWInterfaceLight);PWRefreshTheme(surface);
    Check(CGColorGetComponents(surface.layer.backgroundColor)[0]>.9,@"return to light surface");
    NSLog(@"PASS: workspace selection, app rules, focus and break, strict cooldown, app limits, schedule, temporary color, theme palettes and quick controls.");return 0;
}}
