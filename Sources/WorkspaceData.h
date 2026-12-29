#import <Cocoa/Cocoa.h>

extern NSString *const PaperwashBundleID;
NSString *PWDateKey(NSDate *date);
NSString *PWAppNames(NSArray<NSDictionary *> *apps);
NSDictionary *PWAppRecord(NSURL *url);
NSArray *PWNormalizeDomains(NSString *text);
BOOL PWValidTime(NSString *value);
BOOL PWTimeMatches(NSString *start, NSString *end, NSDate *date);
NSDate *PWTimeWindowEnd(NSString *start, NSString *end, NSDate *date);
NSDate *PWNextMidnight(NSDate *date);
BOOL PWAppListed(NSArray *apps, NSString *identifier);
BOOL PWAppBlocked(NSInteger mode, NSArray *apps, NSString *identifier);
NSDictionary *PWAppearance(NSInteger preset);
NSMutableDictionary *PWWorkspace(NSString *name, NSString *icon, NSInteger finish, BOOL paperEnabled);
NSString *PWApplicationSupportPath(void);

@interface WorkspaceData : NSObject
@property NSMutableArray<NSMutableDictionary *> *workspaces;
@property NSMutableDictionary *activity;
@property NSMutableDictionary *limitUsage;
@property NSMutableArray<NSMutableDictionary *> *limits;
@property NSString *selectedID;
@property NSInteger dailyGoal;
@property NSInteger weeklyGoal;
@property BOOL tracking;
- (void)load;
- (void)save;
- (NSMutableDictionary *)selected;
- (NSMutableDictionary *)workspaceWithID:(NSString *)identifier;
- (NSMutableDictionary *)today;
- (NSMutableDictionary *)dayForDate:(NSDate *)date;
- (void)recordApp:(NSRunningApplication *)app seconds:(NSInteger)seconds focused:(BOOL)focused;
- (void)recordCompletedSession;
- (void)recordInterruption;
- (NSInteger)secondsForApp:(NSString *)identifier;
- (BOOL)appOverLimit:(NSString *)identifier;
- (NSInteger)limitSecondsForApp:(NSString *)identifier date:(NSDate *)date;
- (void)preserveLimitUsageForApp:(NSString *)identifier;
- (NSDictionary *)restrictionForApp:(NSString *)identifier date:(NSDate *)date;
@end
