#import "WorkspaceData.h"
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
static NSInteger PWMinutes(NSString *value) {
    if(value.length!=5 || [value characterAtIndex:2]!=':')return -1;
    for(NSUInteger i=0;i<5;i++)if(i!=2 && ([value characterAtIndex:i]<'0'||[value characterAtIndex:i]>'9'))return -1;
    NSInteger hour=[[value substringToIndex:2] integerValue],minute=[[value substringFromIndex:3] integerValue];
    return hour<24 && minute<60?hour*60+minute:-1;
}
BOOL PWValidTime(NSString *value){return PWMinutes(value)>=0;}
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
    return [@{@"id":NSUUID.UUID.UUIDString,@"name":name,@"icon":icon,@"appearance":PWAppearance(finish),@"paperEnabled":@(paperEnabled),@"adaptive":@NO,@"monitors":@{},@"appMode":@0,@"apps":@[],@"alwaysRules":@NO,@"webMode":@0,@"domains":@[],@"focusMinutes":@25,@"breakMinutes":@5,@"strict":@NO,@"cooldown":@30,@"autoApps":@[],@"scheduleEnabled":@NO,@"scheduleStart":@"09:00",@"scheduleEnd":@"17:00"} mutableCopy];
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
        self.workspaces=[@[study,writing,coding,night,creative] mutableCopy];
    }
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
- (NSDictionary *)restrictionForApp:(NSString *)identifier date:(NSDate *)date {
    for(NSDictionary *limit in self.limits){
        if(![limit[@"id"] isEqualToString:identifier] || (limit[@"enabled"] && ![limit[@"enabled"] boolValue]))continue;
        NSDate *until=nil;NSString *reason=nil;NSInteger allowed=[limit[@"minutes"] integerValue];
        if(allowed>0 && [self limitSecondsForApp:identifier date:date]>=allowed*60){until=PWNextMidnight(date);reason=@"Daily limit reached";}
        if([limit[@"scheduleEnabled"] boolValue]){NSDate *end=PWTimeWindowEnd(limit[@"blockedStart"],limit[@"blockedEnd"],date);if(end&&(!until||[end compare:until]==NSOrderedDescending)){until=end;reason=@"Scheduled restriction";}}
        NSDate *temporary=[NSDate dateWithTimeIntervalSince1970:[limit[@"temporaryUntil"] doubleValue]];if([temporary compare:date]==NSOrderedDescending&&(!until||[temporary compare:until]==NSOrderedDescending)){until=temporary;reason=@"App paused";}
        if(until)return @{@"reason":reason,@"until":until,@"app":limit};return nil;
    }
    return nil;
}
- (BOOL)appOverLimit:(NSString *)identifier {return [self restrictionForApp:identifier date:NSDate.date]!=nil;}
@end
