#import "FocusShield.h"
#import "PaperTheme.h"
#import <QuartzCore/QuartzCore.h>
#import <Carbon/Carbon.h>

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
- (PaperButton *)button:(NSString *)title action:(SEL)selector frame:(NSRect)frame primary:(BOOL)primary {
    PaperButton *button=[[PaperButton alloc]initWithFrame:frame];button.title=title;button.target=self;button.action=selector;button.bordered=NO;button.buttonType=NSButtonTypeMomentaryPushIn;button.primary=primary;button.style=primary?PWButtonRegular:PWButtonQuiet;button.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];return button;
}
- (NSView *)shieldView:(NSScreen *)screen {
    CGFloat w=screen.frame.size.width,h=screen.frame.size.height;NSView *view=[[NSView alloc]initWithFrame:NSMakeRect(0,0,w,h)];PWStyleSurface(view,PWRail(),0,nil);
    CGFloat cardWidth=MIN(590,w-32),cardHeight=MIN(566,h-32),x=(w-cardWidth)/2,y=(h-cardHeight)/2;
    NSView *card=[[NSView alloc]initWithFrame:NSMakeRect(x,y,cardWidth,cardHeight)];PWStyleSurface(card,PWPanel(),19,nil);card.layer.masksToBounds=YES;[view addSubview:card];
    CGFloat masthead=MIN(102,cardHeight*.2);NSView *top=[[NSView alloc]initWithFrame:NSMakeRect(0,cardHeight-masthead,cardWidth,masthead)];PWStyleSurface(top,PWRail(),0,nil);[card addSubview:top];
    PWPhotoView *photo=[[PWPhotoView alloc]initWithFrame:NSMakeRect(cardWidth*.57,0,cardWidth*.43,masthead)];[top addSubview:photo];
    NSTextField *brand=[NSTextField labelWithString:@"paperwash."];brand.font=PWEditorial(28);brand.textColor=PWGray(.97);brand.frame=NSMakeRect(24,(masthead-40)/2,cardWidth*.52-24,40);[top addSubview:brand];
    CGFloat content=cardHeight-masthead;
    CGFloat scale=MIN(1,content/464),topY=content;
    NSImageView *lock=[[NSImageView alloc]initWithFrame:NSMakeRect(cardWidth/2-15,topY-47*scale,30,30)];lock.image=PWSymbol(@"lock.circle",27,PWInk());[card addSubview:lock];
    NSTextField *reason=Centered(self.reason?:@"Access paused",12,nil,PWMute(),NSMakeRect(22,topY-75*scale,cardWidth-44,24));[card addSubview:reason];
    NSTextField *title=Centered(self.appName,36,nil,PWInk(),NSMakeRect(24,topY-128*scale,cardWidth-48,51));title.font=PWEditorial(MIN(38,cardWidth*.065));title.lineBreakMode=NSLineBreakByTruncatingTail;[card addSubview:title];
    NSTextField *countdown=Centered(Remaining(self.until),60,nil,PWInk(),NSMakeRect(16,topY-221*scale,cardWidth-32,82*scale));countdown.font=[NSFont monospacedDigitSystemFontOfSize:MIN(61,cardWidth*.103)*scale weight:NSFontWeightLight];[card addSubview:countdown];[self.countdowns addObject:countdown];
    NSTextField *end=Centered(@"",13,nil,PWMute(),NSMakeRect(20,topY-252*scale,cardWidth-40,22));[card addSubview:end];[self.endLabels addObject:end];
    CGFloat buttonWidth=MIN(410,cardWidth-50),buttonX=(cardWidth-buttonWidth)/2,buttonY=MAX(67,topY-321*scale);
    [card addSubview:[self button:self.returnTitle?:@"Return to an allowed app" action:@selector(returnPressed:) frame:NSMakeRect(buttonX,buttonY,buttonWidth,43) primary:YES]];
    [card addSubview:[self button:@"Emergency access…" action:@selector(emergencyPressed:) frame:NSMakeRect(buttonX,buttonY-46,buttonWidth,37) primary:NO]];
    [card addSubview:Centered(@"Other permitted apps remain available.",11,nil,PWMute(),NSMakeRect(16,13,cardWidth-32,21))];
    return view;
}
- (void)rebuild {
    if(self.rebuilding)return;self.rebuilding=YES;
    for(NSWindow *window in self.mutableWindows)[window close];[self.mutableWindows removeAllObjects];[self.countdowns removeAllObjects];[self.endLabels removeAllObjects];
    for(NSScreen *screen in NSScreen.screens){PWShieldWindow *window=[[PWShieldWindow alloc]initWithContentRect:screen.frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO screen:screen];window.releasedWhenClosed=NO;window.opaque=YES;window.backgroundColor=PWRail();window.hasShadow=NO;window.ignoresMouseEvents=NO;window.hidesOnDeactivate=NO;window.level=self.authenticating?NSNormalWindowLevel-1:NSScreenSaverWindowLevel-2;window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorStationary|NSWindowCollectionBehaviorIgnoresCycle;[window setFrame:screen.frame display:NO];window.contentView=[self shieldView:screen];[window orderFrontRegardless];[self.mutableWindows addObject:window];}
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
