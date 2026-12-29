#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>

@interface PWFocusShield : NSObject
@property(readonly) BOOL visible;
@property(readonly) NSArray<NSWindow *> *windows;
@property NSString *appName;
@property NSString *reason;
@property NSDate *until;
@property NSString *returnTitle;
@property(copy) void (^onReturn)(void);
@property(copy) void (^onEmergency)(void);
- (void)showApp:(NSString *)appName reason:(NSString *)reason until:(NSDate *)until returnTitle:(NSString *)returnTitle;
- (void)update;
- (void)dismiss;
- (void)prepareForAuthentication:(BOOL)authenticating;
- (void)rebuild;
@end

@interface PWInputGuard : NSObject
@property(readonly) BOOL running;
@property(copy) BOOL (^shouldSuppress)(void);
@property(copy) void (^onBlockedInput)(void);
- (BOOL)start;
- (void)stop;
+ (BOOL)permissionGranted;
+ (void)requestPermission;
@end
