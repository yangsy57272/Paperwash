#import <Cocoa/Cocoa.h>

NSArray<NSString *> *PWEPUBChapters(NSString *root, NSError **error);

@interface PWDeskTools : NSObject
@property(nonatomic,readonly) NSArray<NSDictionary *> *library;
@property(nonatomic,readonly) NSArray<NSDictionary *> *notes;
@property(nonatomic,readonly) NSArray<NSDictionary *> *pinnedApps;
@property(nonatomic,copy) BOOL (^canOpenTool)(void);
@property(nonatomic,copy) NSDictionary * (^websiteRestriction)(NSString *host);
@property(nonatomic,copy) void (^websiteGrace)(NSString *host,void (^completion)(BOOL));
@property(nonatomic,copy) void (^onChange)(void);
- (instancetype)initWithDemo:(BOOL)demo;
- (void)setPinnedApplications:(NSArray<NSDictionary *> *)apps;
- (void)openLibrary;
- (void)importReading;
- (void)openReader:(NSDictionary *)record;
- (void)openWriter;
- (void)openSketch;
- (void)openBrowser;
- (void)hideTools;
- (void)refreshTheme;
- (NSString *)activeBrowserHost;
- (void)updateBrowserRestriction;
- (void)save;
@end
