#import <Cocoa/Cocoa.h>
@interface ProbeDelegate:NSObject<NSApplicationDelegate>
@property NSWindow *window;
@end
@implementation ProbeDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)note {self.window=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,360,150) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];self.window.title=@"Paperwash Restriction Test";[self.window center];NSTextField *label=[NSTextField labelWithString:@"Disposable test app — no user data"];label.frame=NSMakeRect(20,60,320,23);[self.window.contentView addSubview:label];[NSApp activateIgnoringOtherApps:YES];[self.window makeKeyAndOrderFront:nil];}
@end
int main(){@autoreleasepool{NSApplication *app=NSApplication.sharedApplication;[app setActivationPolicy:NSApplicationActivationPolicyRegular];ProbeDelegate *delegate=[ProbeDelegate new];app.delegate=delegate;[app run];}return 0;}
