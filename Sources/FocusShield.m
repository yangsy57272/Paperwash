#import "FocusShield.h"
#import <QuartzCore/QuartzCore.h>
#import <Carbon/Carbon.h>

static NSColor *PWGray(CGFloat shade){return [NSColor colorWithSRGBRed:shade green:shade blue:shade alpha:1];}
static NSTextField *Centered(NSString *text,CGFloat size,NSString *font,NSColor *color,NSRect frame){
    NSTextField *label=[NSTextField labelWithString:text?:@""];label.font=font?[NSFont fontWithName:font size:size]:[NSFont systemFontOfSize:size weight:NSFontWeightMedium];if(!label.font)label.font=[NSFont systemFontOfSize:size];label.textColor=color;label.alignment=NSTextAlignmentCenter;label.frame=frame;return label;
}
static NSString *Remaining(NSDate *until){
    if(!until)return @"Restricted";NSInteger seconds=MAX(0,(NSInteger)ceil(until.timeIntervalSinceNow));NSInteger h=seconds/3600,m=(seconds%3600)/60,s=seconds%60;
    return h?[NSString stringWithFormat:@"%02ld:%02ld:%02ld",(long)h,(long)m,(long)s]:[NSString stringWithFormat:@"%02ld:%02ld",(long)m,(long)s];
}
@interface PWShieldWindow : NSWindow
@end
@implementation PWShieldWindow
- (BOOL)canBecomeKeyWindow{return YES;}
- (BOOL)canBecomeMainWindow{return YES;}
@end
@interface PWShieldButton : NSButton
@property BOOL primary;
@end
@implementation PWShieldButton
- (void)drawRect:(NSRect)dirty {
    NSRect rect=NSInsetRect(self.bounds,.5,.5);NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:10 yRadius:10];
    [(self.primary?PWGray(.10):PWGray(.97)) setFill];[shape fill];if(!self.primary){[PWGray(.80)setStroke];[shape stroke];}
    NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:self.primary?NSColor.whiteColor:PWGray(.10)};NSSize size=[self.title sizeWithAttributes:attrs];[self.title drawAtPoint:NSMakePoint((NSWidth(rect)-size.width)/2,(NSHeight(rect)-size.height)/2) withAttributes:attrs];
}
@end
@interface PWFocusShield ()
@property NSMutableArray<NSWindow *> *mutableWindows;
@property NSMutableArray<NSTextField *> *countdowns;
@property NSMutableArray<NSTextField *> *endLabels;
@property NSApplicationPresentationOptions previousOptions;
@property BOOL presentationApplied;
@property BOOL authenticating;
@property BOOL rebuilding;
@end
@implementation PWFocusShield
- (instancetype)init {if((self=[super init])){self.mutableWindows=[NSMutableArray array];self.countdowns=[NSMutableArray array];self.endLabels=[NSMutableArray array];}return self;}
- (NSArray<NSWindow *> *)windows{return [self.mutableWindows copy];}
- (BOOL)visible{return self.mutableWindows.count>0;}
- (void)applyPresentation {
    if(self.presentationApplied||self.authenticating)return;
    self.previousOptions=NSApp.presentationOptions;
    // Setting presentation options may synchronously emit a display-change notification.
    self.presentationApplied=YES;
    @try{NSApp.presentationOptions=NSApplicationPresentationHideDock|NSApplicationPresentationHideMenuBar|NSApplicationPresentationDisableProcessSwitching|NSApplicationPresentationDisableHideApplication;}@catch(NSException *ex){self.presentationApplied=NO;NSLog(@"Paperwash shield presentation: %@",ex.reason);}
}
- (void)restorePresentation {
    if(!self.presentationApplied)return;self.presentationApplied=NO;
    @try{NSApp.presentationOptions=self.previousOptions;}@catch(NSException *ex){NSLog(@"Paperwash restore presentation: %@",ex.reason);}
}
- (void)showApp:(NSString *)appName reason:(NSString *)reason until:(NSDate *)until returnTitle:(NSString *)returnTitle {
    BOOL changed=![self.appName isEqualToString:appName]||![self.reason isEqualToString:reason]||![self.returnTitle isEqualToString:returnTitle];
    self.appName=appName;self.reason=reason;self.until=until;self.returnTitle=returnTitle;
    if(!self.visible||changed)[self rebuild];else[self update];
}
- (PWShieldButton *)button:(NSString *)title action:(SEL)selector frame:(NSRect)frame primary:(BOOL)primary {
    PWShieldButton *button=[[PWShieldButton alloc]initWithFrame:frame];button.title=title;button.target=self;button.action=selector;button.bordered=NO;button.primary=primary;return button;
}
- (NSView *)shieldView:(NSScreen *)screen {
    CGFloat w=screen.frame.size.width,h=screen.frame.size.height;NSView *view=[[NSView alloc]initWithFrame:NSMakeRect(0,0,w,h)];view.wantsLayer=YES;view.layer.backgroundColor=PWGray(.965).CGColor;
    CGFloat cardWidth=MIN(560,w-40),cardHeight=MIN(540,h-40);CGFloat x=(w-cardWidth)/2,y=(h-cardHeight)/2;
    NSView *card=[[NSView alloc]initWithFrame:NSMakeRect(x,y,cardWidth,cardHeight)];card.wantsLayer=YES;card.layer.backgroundColor=NSColor.whiteColor.CGColor;card.layer.borderWidth=1;card.layer.borderColor=PWGray(.84).CGColor;card.layer.cornerRadius=20;[view addSubview:card];
    CGFloat center=cardHeight;
    NSTextField *brand=Centered(@"paperwash.",24,@"Georgia-Bold",PWGray(.10),NSMakeRect(20,center-67,cardWidth-40,36));[card addSubview:brand];
    [card addSubview:Centered(self.reason.uppercaseString,11,nil,PWGray(.42),NSMakeRect(20,center-100,cardWidth-40,20))];
    NSTextField *title=Centered(self.appName,31,@"Georgia",PWGray(.10),NSMakeRect(24,center-153,cardWidth-48,44));title.lineBreakMode=NSLineBreakByTruncatingTail;[card addSubview:title];
    [card addSubview:Centered(@"This app is currently unavailable.",14,nil,PWGray(.42),NSMakeRect(20,center-186,cardWidth-40,22))];
    NSTextField *countdown=Centered(Remaining(self.until),54,nil,PWGray(.10),NSMakeRect(20,center-277,cardWidth-40,72));countdown.font=[NSFont monospacedDigitSystemFontOfSize:54 weight:NSFontWeightRegular];[card addSubview:countdown];[self.countdowns addObject:countdown];
    NSTextField *end=Centered(@"",12,nil,PWGray(.43),NSMakeRect(20,center-312,cardWidth-40,20));[card addSubview:end];[self.endLabels addObject:end];
    CGFloat buttonY=MAX(69,center-388);[card addSubview:[self button:self.returnTitle?:@"Return to an allowed app" action:@selector(returnPressed:) frame:NSMakeRect(28,buttonY,cardWidth-56,45) primary:YES]];
    [card addSubview:[self button:@"Emergency access…" action:@selector(emergencyPressed:) frame:NSMakeRect(28,buttonY-54,cardWidth-56,41) primary:NO]];
    [card addSubview:Centered(@"Other permitted apps remain available.",11,nil,PWGray(.46),NSMakeRect(20,18,cardWidth-40,18))];
    return view;
}
- (void)rebuild {
    if(self.rebuilding)return;self.rebuilding=YES;
    for(NSWindow *window in self.mutableWindows)[window close];[self.mutableWindows removeAllObjects];[self.countdowns removeAllObjects];[self.endLabels removeAllObjects];
    for(NSScreen *screen in NSScreen.screens){PWShieldWindow *window=[[PWShieldWindow alloc]initWithContentRect:screen.frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO screen:screen];window.releasedWhenClosed=NO;window.opaque=YES;window.backgroundColor=PWGray(.965);window.hasShadow=NO;window.ignoresMouseEvents=NO;window.hidesOnDeactivate=NO;window.level=self.authenticating?NSNormalWindowLevel-1:NSScreenSaverWindowLevel-2;window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;[window setFrame:screen.frame display:NO];window.contentView=[self shieldView:screen];[window orderFrontRegardless];[self.mutableWindows addObject:window];}
    [NSApp activateIgnoringOtherApps:YES];[self.mutableWindows.firstObject makeKeyAndOrderFront:nil];[self applyPresentation];[self update];self.rebuilding=NO;
}
- (void)update {
    NSString *remaining=Remaining(self.until);for(NSTextField *label in self.countdowns)label.stringValue=remaining;
    NSString *endText=@"Available when your restriction ends";
    if(self.until){NSDateFormatter *formatter=[NSDateFormatter new];formatter.dateStyle=NSDateFormatterMediumStyle;formatter.timeStyle=NSDateFormatterShortStyle;endText=[NSString stringWithFormat:@"Available %@",[formatter stringFromDate:self.until]];}
    for(NSTextField *label in self.endLabels)label.stringValue=endText;
}
- (void)returnPressed:(id)sender {if(self.onReturn)self.onReturn();}
- (void)emergencyPressed:(id)sender {if(self.onEmergency)self.onEmergency();}
- (void)prepareForAuthentication:(BOOL)authenticating {self.authenticating=authenticating;if(authenticating){[self restorePresentation];for(NSWindow *w in self.mutableWindows)w.level=NSNormalWindowLevel-1;}else if(self.visible){for(NSWindow *w in self.mutableWindows){w.level=NSScreenSaverWindowLevel-2;[w orderFrontRegardless];}[self applyPresentation];}}
- (void)dismiss {self.authenticating=NO;NSArray *windows=[self.mutableWindows copy];[self.mutableWindows removeAllObjects];for(NSWindow *window in windows){[window orderOut:nil];[window close];}[self restorePresentation];[self.countdowns removeAllObjects];[self.endLabels removeAllObjects];self.appName=nil;self.reason=nil;self.until=nil;self.returnTitle=nil;}
- (void)dealloc {[self dismiss];}
@end

@interface PWInputGuard ()
@property CFMachPortRef eventTap;
@property CFRunLoopSourceRef source;
@property BOOL callbackScheduled;
@end
static CGEventRef GuardCallback(CGEventTapProxy proxy,CGEventType type,CGEventRef event,void *context){
    PWInputGuard *guard=(__bridge PWInputGuard *)context;
    if(type==kCGEventTapDisabledByTimeout||type==kCGEventTapDisabledByUserInput){if(guard.eventTap)CGEventTapEnable(guard.eventTap,true);return event;}
    // Preserve macOS's emergency controls and Paperwash's unlock shortcut.
    if(type==kCGEventKeyDown||type==kCGEventKeyUp){CGEventFlags flags=CGEventGetFlags(event);int64_t key=CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode);if((key==kVK_Escape&&(flags&kCGEventFlagMaskCommand)&&(flags&kCGEventFlagMaskAlternate))||(key==kVK_ANSI_L&&(flags&kCGEventFlagMaskControl)&&(flags&kCGEventFlagMaskAlternate)))return event;}
    if(!guard.shouldSuppress||!guard.shouldSuppress())return event;
    if(!guard.callbackScheduled){guard.callbackScheduled=YES;dispatch_async(dispatch_get_main_queue(),^{guard.callbackScheduled=NO;if(guard.onBlockedInput)guard.onBlockedInput();});}
    return NULL;
}
@implementation PWInputGuard
+ (BOOL)permissionGranted {return AXIsProcessTrusted();}
+ (void)requestPermission {NSDictionary *options=@{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES};AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);}
- (BOOL)running{return self.eventTap!=NULL;}
- (BOOL)start {
    if(self.running)return YES;if(![PWInputGuard permissionGranted])return NO;
    CGEventMask mask=CGEventMaskBit(kCGEventKeyDown)|CGEventMaskBit(kCGEventKeyUp)|CGEventMaskBit(kCGEventLeftMouseDown)|CGEventMaskBit(kCGEventLeftMouseUp)|CGEventMaskBit(kCGEventRightMouseDown)|CGEventMaskBit(kCGEventRightMouseUp)|CGEventMaskBit(kCGEventOtherMouseDown)|CGEventMaskBit(kCGEventOtherMouseUp)|CGEventMaskBit(kCGEventScrollWheel);
    self.eventTap=CGEventTapCreate(kCGSessionEventTap,kCGHeadInsertEventTap,kCGEventTapOptionDefault,mask,GuardCallback,(__bridge void *)self);if(!self.eventTap)return NO;
    self.source=CFMachPortCreateRunLoopSource(NULL,self.eventTap,0);CFRunLoopAddSource(CFRunLoopGetMain(),self.source,kCFRunLoopCommonModes);CGEventTapEnable(self.eventTap,true);return YES;
}
- (void)stop {if(self.eventTap){CGEventTapEnable(self.eventTap,false);if(self.source){CFRunLoopRemoveSource(CFRunLoopGetMain(),self.source,kCFRunLoopCommonModes);CFRelease(self.source);self.source=NULL;}CFMachPortInvalidate(self.eventTap);CFRelease(self.eventTap);self.eventTap=NULL;}}
- (void)dealloc {[self stop];}
@end
