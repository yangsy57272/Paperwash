#import "WorkspaceData.h"
#import "DisplayExtras.h"
NSString *const PaperwashBundleID=@"local.paperwash.display";

NSString *PWDateKey(NSDate *date) {
    static NSDateFormatter *formatter;
    if(!formatter){formatter=[NSDateFormatter new];formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];formatter.dateFormat=@"yyyy-MM-dd";}
    return [formatter stringFromDate:date];
}
NSString *PWAppNames(NSArray<NSDictionary *> *apps) {
    return apps.count?[[apps valueForKey:@"name"] componentsJoinedByString:@", "]:@"None selected";
}
NSDictionary *PWAppRecord(NSURL *url) {
    NSBundle *bundle=[NSBundle bundleWithURL:url];NSString *identifier=bundle.bundleIdentifier;
    if(!identifier || [identifier isEqualToString:PaperwashBundleID])return nil;
    return @{@"id":identifier,@"name":url.lastPathComponent.stringByDeletingPathExtension,@"path":url.path};
}
BOOL PWAppListed(NSArray *apps,NSString *identifier) {
    if(!identifier)return NO;
    for(NSDictionary *app in apps)if([app[@"id"] isEqualToString:identifier])return YES;
    return NO;
}
BOOL PWAppBlocked(NSInteger mode,NSArray *apps,NSString *identifier) {
    if(mode==1)return PWAppListed(apps,identifier);
    if(mode==2 && apps.count)return !PWAppListed(apps,identifier);
    return NO;
}
NSArray *PWNormalizeDomains(NSString *text) {
    NSMutableOrderedSet *domains=[NSMutableOrderedSet orderedSet];
    NSCharacterSet *separators=[NSCharacterSet characterSetWithCharactersInString:@",;\n\r\t "];
    NSRegularExpression *valid=[NSRegularExpression regularExpressionWithPattern:@"^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$|^localhost$" options:0 error:nil];
    for(NSString *raw in [text componentsSeparatedByCharactersInSet:separators]){
        NSString *value=raw.lowercaseString;
        if(!value.length)continue;
        if([value hasPrefix:@"*."])value=[value substringFromIndex:2];
        if(![value containsString:@"://"])value=[@"https://" stringByAppendingString:value];
        NSString *host=[NSURL URLWithString:value].host.lowercaseString;
        if([host hasSuffix:@"."])host=[host substringToIndex:host.length-1];
        if(host.length && host.length<=253 && [valid numberOfMatchesInString:host options:0 range:NSMakeRange(0,host.length)]==1)[domains addObject:host];
    }
    return domains.array;
}
BOOL PWHostMatchesDomain(NSString *host,NSString *domain){
    if(!host.length||!domain.length)return NO;NSString *h=host.lowercaseString,*d=domain.lowercaseString;
    return [h isEqualToString:d]||[h hasSuffix:[@"." stringByAppendingString:d]];
}
BOOL PWHostListed(NSString *host,NSArray<NSString *> *domains){for(NSString *domain in domains)if(PWHostMatchesDomain(host,domain))return YES;return NO;}
static NSInteger PWMinutes(NSString *value) {
    if(value.length!=5 || [value characterAtIndex:2]!=':')return -1;
    for(NSUInteger i=0;i<5;i++)if(i!=2 && ([value characterAtIndex:i]<'0'||[value characterAtIndex:i]>'9'))return -1;
    NSInteger hour=[[value substringToIndex:2] integerValue],minute=[[value substringFromIndex:3] integerValue];
    return hour<24 && minute<60?hour*60+minute:-1;
}
BOOL PWValidTime(NSString *value){return PWMinutes(value)>=0;}
NSInteger PWMinutesUntilTime(NSString *time,NSDate *date){NSInteger target=PWMinutes(time);if(target<0)return -1;NSDateComponents *c=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:date];return (target-(c.hour*60+c.minute)+1440)%1440;}
BOOL PWTimeMatches(NSString *start,NSString *end,NSDate *date){
    NSInteger s=PWMinutes(start),e=PWMinutes(end);
    if(s<0||e<0||s==e)return NO;
    NSDateComponents *c=[[NSCalendar currentCalendar] components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:date];NSInteger n=c.hour*60+c.minute;
    return s<e?(n>=s&&n<e):(n>=s||n<e);
}
NSDate *PWNextMidnight(NSDate *date){NSCalendar *calendar=NSCalendar.currentCalendar;NSDate *start=[calendar startOfDayForDate:date];return [calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:start options:0];}
NSDate *PWTimeWindowEnd(NSString *start,NSString *end,NSDate *date){
    if(!PWTimeMatches(start,end,date))return nil;
    NSInteger minutes=PWMinutes(end);NSCalendar *calendar=NSCalendar.currentCalendar;NSDate *day=[calendar startOfDayForDate:date];
    NSDate *finish=[calendar dateBySettingHour:minutes/60 minute:minutes%60 second:0 ofDate:day options:NSCalendarMatchNextTime];
    if([finish compare:date]!=NSOrderedDescending){NSDate *next=[calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:day options:0];finish=[calendar dateBySettingHour:minutes/60 minute:minutes%60 second:0 ofDate:next options:NSCalendarMatchNextTime];}
    return finish;
}
NSDictionary *PWAppearance(NSInteger preset){
    switch(preset){
        case 1:return @{@"desaturate":@1,@"warmth":@0.00,@"matte":@0.12,@"grain":@0.15,@"dim":@0.10,@"preset":@1};
        case 2:return @{@"desaturate":@1,@"warmth":@0.56,@"matte":@0.28,@"grain":@0.28,@"dim":@0.10,@"preset":@2};
        default:return @{@"desaturate":@1,@"warmth":@0.00,@"matte":@0.21,@"grain":@0.22,@"dim":@0.07,@"preset":@0};
    }
}
NSMutableDictionary *PWWorkspace(NSString *name,NSString *icon,NSInteger finish,BOOL paperEnabled){
    return [@{@"id":NSUUID.UUID.UUIDString,@"name":name,@"icon":icon,@"appearance":PWAppearance(finish),@"paperEnabled":@(paperEnabled),@"toneMode":paperEnabled?@"paper":@"color",@"toneAppearances":@{},@"adaptive":@NO,@"monitors":@{},@"appMode":@0,@"apps":@[],@"alwaysRules":@NO,@"webMode":@0,@"domains":@[],@"focusMinutes":@25,@"breakMinutes":@5,@"strict":@NO,@"cooldown":@30,@"autoApps":@[],@"scheduleEnabled":@NO,@"scheduleStart":@"09:00",@"scheduleEnd":@"17:00"} mutableCopy];
}
NSString *PWApplicationSupportPath(void){
    NSString *base=NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject;
    NSString *path=[base stringByAppendingPathComponent:@"Paperwash"];
    return path;
}
static NSArray *RecordsForPaths(NSArray<NSString *> *paths){
    NSMutableArray *records=[NSMutableArray array];
    for(NSString *path in paths){NSDictionary *app=PWAppRecord([NSURL fileURLWithPath:path]);if(app && !PWAppListed(records,app[@"id"]))[records addObject:app];}
    return records;
}
@implementation WorkspaceData
- (void)load {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    NSArray *saved=[defaults arrayForKey:@"workspaces.v1"];
    self.workspaces=[NSMutableArray array];
    for(NSDictionary *record in saved){if(![record isKindOfClass:NSDictionary.class]||![record[@"id"] isKindOfClass:NSString.class])continue;NSMutableDictionary *profile=PWWorkspace(@"Workspace",@"square.grid.2x2",0,YES);[profile addEntriesFromDictionary:record];[self.workspaces addObject:profile];}
    if(!self.workspaces.count){
        NSMutableDictionary *study=PWWorkspace(@"Study",@"book.closed",0,YES);
        NSMutableDictionary *writing=PWWorkspace(@"Writing",@"pencil.line",1,YES);
        NSMutableDictionary *coding=PWWorkspace(@"Coding",@"chevron.left.forwardslash.chevron.right",0,YES);
        NSMutableDictionary *night=PWWorkspace(@"Night",@"moon.stars",2,YES);
        NSMutableDictionary *creative=PWWorkspace(@"Creative",@"sparkle",0,NO);
        NSDictionary *oldAppearance=[defaults dictionaryForKey:@"settings"];if(oldAppearance){NSMutableDictionary *neutral=[oldAppearance mutableCopy];neutral[@"warmth"]=@0;study[@"appearance"]=neutral;}
        NSArray *oldApps=[defaults arrayForKey:@"blockedApps"];if(oldApps.count){study[@"appMode"]=@1;study[@"apps"]=oldApps;}
        else {study[@"appMode"]=@2;study[@"apps"]=RecordsForPaths(@[@"/Applications/Google Chrome.app",@"/System/Applications/Preview.app",@"/System/Applications/Notes.app",@"/System/Applications/Calculator.app",@"/Applications/Microsoft Word.app",@"/Applications/ChatGPT.app"]);}
        study[@"domains"]=@[@"google.com",@"google.com.hk"];
        writing[@"appMode"]=@2;writing[@"apps"]=RecordsForPaths(@[@"/Applications/Microsoft Word.app",@"/Applications/Pages.app",@"/System/Applications/Notes.app",@"/Applications/Google Chrome.app",@"/System/Applications/Preview.app",@"/Applications/Typora.app"]);writing[@"focusMinutes"]=@45;
        coding[@"appearance"]=@{@"desaturate":@0,@"warmth":@.12,@"matte":@.08,@"grain":@.06,@"dim":@.04,@"preset":@-1};coding[@"focusMinutes"]=@60;
        coding[@"apps"]=RecordsForPaths(@[@"/Applications/Visual Studio Code.app",@"/Applications/Xcode.app",@"/System/Applications/Utilities/Terminal.app",@"/Applications/Google Chrome.app",@"/Applications/GitHub Desktop.app"]);coding[@"appMode"]=@2;
        night[@"appearance"]=@{@"desaturate":@1,@"warmth":@.73,@"matte":@.25,@"grain":@.20,@"dim":@.38,@"preset":@-1};night[@"adaptive"]=@YES;
        coding[@"toneMode"]=@"custom";night[@"toneMode"]=@"custom";
        self.workspaces=[@[study,writing,coding,night,creative] mutableCopy];
    }
    for(NSMutableDictionary *profile in self.workspaces){if(!profile[@"toneAppearances"])profile[@"toneAppearances"]=@{};if(!profile[@"toneMode"])profile[@"toneMode"]=[profile[@"paperEnabled"] boolValue]?@"paper":@"color";}
    self.toneSchedule=[PWDefaultToneSchedule() mutableCopy];NSDictionary *storedSchedule=[defaults dictionaryForKey:@"toneSchedule.v1"];if(storedSchedule)[self.toneSchedule addEntriesFromDictionary:storedSchedule];
    self.trueColorApps=[defaults arrayForKey:@"trueColorApps.v1"]?:@[];
    self.windDown=[@{@"enabled":@NO,@"start":@"22:30",@"end":@"07:00",@"apps":@[],@"domains":@[],@"notification":@YES} mutableCopy];NSDictionary *wind=[defaults dictionaryForKey:@"windDown.v1"];if(wind)[self.windDown addEntriesFromDictionary:wind];
    self.siteLimits=[NSMutableArray array];for(NSDictionary *rule in [defaults arrayForKey:@"siteLimits.v1"]){if([rule isKindOfClass:NSDictionary.class]&&[rule[@"domain"] isKindOfClass:NSString.class])[self.siteLimits addObject:[rule mutableCopy]];}
    self.siteUsage=[[defaults dictionaryForKey:@"siteUsage.v1"] mutableCopy]?:[NSMutableDictionary dictionary];
    self.graceLedger=[[defaults dictionaryForKey:@"graceLedger.v1"] mutableCopy]?:[NSMutableDictionary dictionary];self.graceExpiry=[[defaults dictionaryForKey:@"graceExpiry.v1"] mutableCopy]?:[NSMutableDictionary dictionary];self.sessionProtection=[[defaults dictionaryForKey:@"sessionProtection.v1"] mutableCopy]?:[NSMutableDictionary dictionary];
    self.selectedID=[defaults stringForKey:@"workspace.selected"] ?: self.workspaces.firstObject[@"id"];
    if(![self workspaceWithID:self.selectedID])self.selectedID=self.workspaces.firstObject[@"id"];
    self.activity=[[defaults dictionaryForKey:@"activity.v1"] mutableCopy] ?: [NSMutableDictionary dictionary];
    self.limitUsage=[[defaults dictionaryForKey:@"screenTimeUsage.v1"] mutableCopy] ?: [NSMutableDictionary dictionary];
    self.limits=[NSMutableArray array];for(NSDictionary *limit in [defaults arrayForKey:@"dailyLimits.v1"]){if([limit isKindOfClass:NSDictionary.class]){NSMutableDictionary *record=[@{@"enabled":@YES,@"scheduleEnabled":@NO,@"blockedStart":@"22:00",@"blockedEnd":@"07:00",@"temporaryUntil":@0} mutableCopy];[record addEntriesFromDictionary:limit];[self.limits addObject:record];}}
    NSInteger goal=[defaults integerForKey:@"goalMinutes"];self.dailyGoal=goal>0?goal:120;NSInteger week=[defaults integerForKey:@"weeklyGoalMinutes"];self.weeklyGoal=week>0?week:600;
    self.tracking=[defaults objectForKey:@"trackLocalActivity"]?[defaults boolForKey:@"trackLocalActivity"]:YES;
}
- (void)save {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;[defaults setObject:self.workspaces forKey:@"workspaces.v1"];[defaults setObject:self.selectedID forKey:@"workspace.selected"];[defaults setObject:self.activity forKey:@"activity.v1"];[defaults setObject:self.limitUsage?:@{} forKey:@"screenTimeUsage.v1"];[defaults setObject:self.limits forKey:@"dailyLimits.v1"];[defaults setInteger:self.dailyGoal forKey:@"goalMinutes"];[defaults setInteger:self.weeklyGoal forKey:@"weeklyGoalMinutes"];[defaults setBool:self.tracking forKey:@"trackLocalActivity"];
    [defaults setObject:self.toneSchedule?:PWDefaultToneSchedule() forKey:@"toneSchedule.v1"];[defaults setObject:self.trueColorApps?:@[] forKey:@"trueColorApps.v1"];[defaults setObject:self.windDown?:@{} forKey:@"windDown.v1"];[defaults setObject:self.siteLimits?:@[] forKey:@"siteLimits.v1"];[defaults setObject:self.siteUsage?:@{} forKey:@"siteUsage.v1"];[defaults setObject:self.graceLedger?:@{} forKey:@"graceLedger.v1"];[defaults setObject:self.graceExpiry?:@{} forKey:@"graceExpiry.v1"];[defaults setObject:self.sessionProtection?:@{} forKey:@"sessionProtection.v1"];
}
- (NSMutableDictionary *)workspaceWithID:(NSString *)identifier {for(NSMutableDictionary *profile in self.workspaces)if([profile[@"id"] isEqualToString:identifier])return profile;return nil;}
- (NSMutableDictionary *)selected{return [self workspaceWithID:self.selectedID] ?: self.workspaces.firstObject;}
- (NSMutableDictionary *)dayForDate:(NSDate *)date {
    NSString *key=PWDateKey(date);NSMutableDictionary *day=[self.activity[key] mutableCopy]?:[NSMutableDictionary dictionary];
    if(!day[@"apps"])day[@"apps"]=@{};if(!day[@"focus"])day[@"focus"]=@0;if(!day[@"sessions"])day[@"sessions"]=@0;if(!day[@"interruptions"])day[@"interruptions"]=@0;
    self.activity[key]=day;return day;
}
- (NSMutableDictionary *)today{return [self dayForDate:NSDate.date];}
- (NSInteger)limitSecondsForApp:(NSString *)identifier date:(NSDate *)date {
    NSString *key=PWDateKey(date);NSInteger recorded=[self.limitUsage[key][identifier] integerValue];NSInteger historic=[self.activity[key][@"apps"][identifier][@"seconds"] integerValue];return MAX(recorded,historic);
}
- (void)preserveLimitUsageForApp:(NSString *)identifier {
    if(!identifier)return;if(!self.limitUsage)self.limitUsage=[NSMutableDictionary dictionary];NSString *key=PWDateKey(NSDate.date);NSMutableDictionary *ledger=[self.limitUsage[key] mutableCopy]?:[NSMutableDictionary dictionary];ledger[identifier]=@([self limitSecondsForApp:identifier date:NSDate.date]);self.limitUsage[key]=ledger;
}
- (void)recordApp:(NSRunningApplication *)app seconds:(NSInteger)seconds focused:(BOOL)focused {
    NSString *identifier=app.bundleIdentifier;if(seconds<=0||!identifier||[identifier isEqualToString:PaperwashBundleID])return;
    if(PWAppListed(self.limits,identifier)){[self preserveLimitUsageForApp:identifier];NSString *key=PWDateKey(NSDate.date);NSMutableDictionary *ledger=[self.limitUsage[key] mutableCopy];ledger[identifier]=@([ledger[identifier] integerValue]+seconds);self.limitUsage[key]=ledger;}
    if(!self.tracking)return;
    NSMutableDictionary *day=[self today],*apps=[day[@"apps"] mutableCopy];NSMutableDictionary *item=[apps[identifier] mutableCopy]?:[NSMutableDictionary dictionary];item[@"name"]=app.localizedName?:identifier;item[@"seconds"]=@([item[@"seconds"] integerValue]+seconds);apps[identifier]=item;day[@"apps"]=apps;
    if(focused)day[@"focus"]=@([day[@"focus"] integerValue]+seconds);
}
- (void)recordCompletedSession {if(self.tracking){NSMutableDictionary *day=[self today];day[@"sessions"]=@([day[@"sessions"] integerValue]+1);}}
- (void)recordInterruption {if(self.tracking){NSMutableDictionary *day=[self today];day[@"interruptions"]=@([day[@"interruptions"] integerValue]+1);}}
- (NSInteger)secondsForApp:(NSString *)identifier {return [[self today][@"apps"][identifier][@"seconds"] integerValue];}
- (NSDictionary *)windDownRestriction:(NSDate *)date {
    if(![self.windDown[@"enabled"] boolValue])return nil;NSDate *end=PWTimeWindowEnd(self.windDown[@"start"],self.windDown[@"end"],date);return end?@{@"reason":@"Evening wind-down",@"until":end}:nil;
}
- (NSDictionary *)restrictionForApp:(NSString *)identifier date:(NSDate *)date {
    NSDictionary *wind=PWAppListed(self.windDown[@"apps"],identifier)?[self windDownRestriction:date]:nil;NSDate *until=wind[@"until"];NSString *reason=wind[@"reason"];
    for(NSDictionary *limit in self.limits){
        if(![limit[@"id"] isEqualToString:identifier] || (limit[@"enabled"] && ![limit[@"enabled"] boolValue]))continue;
        if([limit[@"alwaysBlocked"] boolValue])return @{@"reason":@"App blocked"};
        NSInteger allowed=[limit[@"minutes"] integerValue];
        if(allowed>0 && [self limitSecondsForApp:identifier date:date]>=allowed*60){NSDate *midnight=PWNextMidnight(date);if(!until||[midnight compare:until]==NSOrderedDescending){until=midnight;reason=@"Daily limit reached";}}
        if([limit[@"scheduleEnabled"] boolValue]){NSDate *end=PWTimeWindowEnd(limit[@"blockedStart"],limit[@"blockedEnd"],date);if(end&&(!until||[end compare:until]==NSOrderedDescending)){until=end;reason=@"Scheduled restriction";}}
        NSDate *temporary=[NSDate dateWithTimeIntervalSince1970:[limit[@"temporaryUntil"] doubleValue]];if([temporary compare:date]==NSOrderedDescending&&(!until||[temporary compare:until]==NSOrderedDescending)){until=temporary;reason=@"App paused";}
    }
    return until?@{@"reason":reason,@"until":until}:nil;
}
- (NSInteger)secondsForSite:(NSString *)domain date:(NSDate *)date {return [self.siteUsage[PWDateKey(date)][domain] integerValue];}
- (void)recordSiteHost:(NSString *)host seconds:(NSInteger)seconds date:(NSDate *)date {
    if(!host.length||seconds<=0)return;if(!self.siteUsage)self.siteUsage=[NSMutableDictionary dictionary];NSString *key=PWDateKey(date);NSMutableDictionary *day=[self.siteUsage[key] mutableCopy]?:[NSMutableDictionary dictionary];BOOL matched=NO;
    for(NSDictionary *rule in self.siteLimits){NSString *domain=rule[@"domain"];if((!rule[@"enabled"]||[rule[@"enabled"] boolValue])&&PWHostMatchesDomain(host,domain)){day[domain]=@([day[domain] integerValue]+seconds);matched=YES;}}
    if(matched)self.siteUsage[key]=day;
}
- (NSDictionary *)restrictionForSite:(NSString *)host date:(NSDate *)date {
    if(!host.length)return nil;
    for(NSString *key in self.graceExpiry)if([key hasPrefix:@"site:"]&&PWHostMatchesDomain(host,[key substringFromIndex:5])&&[self graceUntil:key date:date])return nil;
    NSDictionary *wind=PWHostListed(host,self.windDown[@"domains"])?[self windDownRestriction:date]:nil;NSDate *until=wind[@"until"];NSString *reason=wind[@"reason"];
    for(NSDictionary *rule in self.siteLimits){NSString *domain=rule[@"domain"];if(!PWHostMatchesDomain(host,domain)||(rule[@"enabled"]&&![rule[@"enabled"] boolValue]))continue;
        if([self graceUntil:[@"site:" stringByAppendingString:domain] date:date])continue;
        if([rule[@"alwaysBlocked"] boolValue])return @{@"reason":@"Website blocked",@"domain":domain};
        NSInteger budget=[rule[@"minutes"] integerValue];if(budget>0&&[self secondsForSite:domain date:date]>=budget*60){NSDate *end=PWNextMidnight(date);if(!until||[end compare:until]==NSOrderedDescending){until=end;reason=@"Daily website limit reached";}}
        if([rule[@"scheduleEnabled"] boolValue]){NSDate *end=PWTimeWindowEnd(rule[@"blockedStart"],rule[@"blockedEnd"],date);if(end&&(!until||[end compare:until]==NSOrderedDescending)){until=end;reason=@"Website schedule";}}
    }
    return until?@{@"reason":reason,@"until":until}:nil;
}
- (NSDictionary *)blockedSitePolicy:(NSDate *)date {
    NSMutableOrderedSet *domains=[NSMutableOrderedSet orderedSetWithArray:self.windDown[@"domains"]?:@[]];for(NSDictionary *rule in self.siteLimits)if(rule[@"domain"])[domains addObject:rule[@"domain"]];NSMutableDictionary *blocked=[NSMutableDictionary dictionary];
    for(NSString *domain in domains){NSDictionary *restriction=[self restrictionForSite:domain date:date];if(!restriction)continue;NSMutableDictionary *record=[@{@"reason":restriction[@"reason"]?:@"Website restricted"} mutableCopy];NSDate *end=restriction[@"until"];if(end)record[@"until"]=@(end.timeIntervalSince1970);blocked[domain]=record;}return blocked;
}
- (BOOL)canGrantGrace:(NSString *)key date:(NSDate *)date{return key.length && ![self.graceLedger[PWDateKey(date)][key] boolValue];}
- (void)grantGrace:(NSString *)key date:(NSDate *)date {if(![self canGrantGrace:key date:date])return;if(!self.graceLedger)self.graceLedger=[NSMutableDictionary dictionary];if(!self.graceExpiry)self.graceExpiry=[NSMutableDictionary dictionary];NSString *dayKey=PWDateKey(date);NSMutableDictionary *day=[self.graceLedger[dayKey] mutableCopy]?:[NSMutableDictionary dictionary];day[key]=@YES;self.graceLedger[dayKey]=day;self.graceExpiry[key]=@(date.timeIntervalSince1970+5*60);}
- (NSDate *)graceUntil:(NSString *)key date:(NSDate *)date {NSDate *expiry=[NSDate dateWithTimeIntervalSince1970:[self.graceExpiry[key] doubleValue]];return [expiry compare:date]==NSOrderedDescending?expiry:nil;}
- (NSDictionary *)protectedRules {NSMutableArray *rules=[NSMutableArray array];for(NSDictionary *p in self.workspaces)[rules addObject:@{@"id":p[@"id"],@"name":p[@"name"],@"appMode":p[@"appMode"],@"apps":p[@"apps"],@"alwaysRules":p[@"alwaysRules"],@"webMode":p[@"webMode"],@"domains":p[@"domains"],@"strict":p[@"strict"],@"cooldown":p[@"cooldown"],@"focusMinutes":p[@"focusMinutes"],@"breakMinutes":p[@"breakMinutes"]}];return @{@"limits":self.limits?:@[],@"siteLimits":self.siteLimits?:@[],@"windDown":self.windDown?:@{},@"rules":rules,@"limitUsage":self.limitUsage?:@{},@"siteUsage":self.siteUsage?:@{},@"graceLedger":self.graceLedger?:@{},@"graceExpiry":self.graceExpiry?:@{},@"session":self.sessionProtection?:@{}};}
- (void)restoreProtectedRules:(NSDictionary *)record {
    if(![record isKindOfClass:NSDictionary.class])return;
    self.limits=[NSMutableArray array];for(NSDictionary *rule in record[@"limits"])[self.limits addObject:[rule mutableCopy]];
    self.siteLimits=[NSMutableArray array];for(NSDictionary *rule in record[@"siteLimits"])[self.siteLimits addObject:[rule mutableCopy]];
    if(record[@"windDown"])self.windDown=[record[@"windDown"] mutableCopy];
    for(NSDictionary *saved in record[@"rules"]){NSMutableDictionary *profile=[self workspaceWithID:saved[@"id"]];if(!profile){profile=PWWorkspace(saved[@"name"],@"square.grid.2x2",0,YES);[self.workspaces addObject:profile];}for(NSString *key in saved)profile[key]=saved[key];}
    for(NSString *which in @[@"limitUsage",@"siteUsage"]){NSMutableDictionary *target=[which isEqualToString:@"limitUsage"]?self.limitUsage:self.siteUsage;for(NSString *day in record[which]){NSMutableDictionary *values=[target[day] mutableCopy]?:[NSMutableDictionary dictionary];for(NSString *key in record[which][day])values[key]=@(MAX([values[key] integerValue],[record[which][day][key] integerValue]));target[day]=values;}}
    if(record[@"graceLedger"])self.graceLedger=[record[@"graceLedger"] mutableCopy];if(record[@"graceExpiry"])self.graceExpiry=[record[@"graceExpiry"] mutableCopy];if(record[@"session"])self.sessionProtection=[record[@"session"] mutableCopy];
}
- (BOOL)appOverLimit:(NSString *)identifier {return [self restrictionForApp:identifier date:NSDate.date]!=nil;}
@end
