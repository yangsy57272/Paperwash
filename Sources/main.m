#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <Carbon/Carbon.h>
#import <dlfcn.h>
#import "WorkspaceData.h"
#import "BrowserBridge.h"
#import "FocusShield.h"
#import <LocalAuthentication/LocalAuthentication.h>

static NSColor *Ink(void) { return [NSColor colorWithSRGBRed:0.09 green:0.09 blue:0.09 alpha:1]; }
static NSColor *Muted(void) { return [NSColor colorWithSRGBRed:0.42 green:0.42 blue:0.42 alpha:1]; }
static CGFloat Clamp(CGFloat v) { return fmax(0, fmin(1, v)); }
static NSColor *RGB(CGFloat r, CGFloat g, CGFloat b, CGFloat alpha) {
    return [NSColor colorWithSRGBRed:Clamp(r) green:Clamp(g) blue:Clamp(b) alpha:Clamp(alpha)];
}

@interface PaperSettings : NSObject
@property CGFloat desaturate, warmth, matte, grain, dim;
@property NSInteger preset;
- (void)loadDictionary:(NSDictionary *)dictionary;
- (NSDictionary *)dictionary;
- (void)applyPreset:(NSInteger)preset;
@end
@implementation PaperSettings
- (void)applyPreset:(NSInteger)preset {
    self.preset = preset;
    switch (preset) {
        case 1: self.desaturate = 1; self.warmth = 0.00; self.matte = 0.12; self.grain = 0.15; self.dim = 0.10; break;
        case 2: self.desaturate = 1; self.warmth = 0.56; self.matte = 0.28; self.grain = 0.28; self.dim = 0.10; break;
        default: self.desaturate = 1; self.warmth = 0.00; self.matte = 0.21; self.grain = 0.22; self.dim = 0.07; break;
    }
}
- (void)loadDictionary:(NSDictionary *)d {
    [self applyPreset:0];if(!d)return;
    self.desaturate=[d[@"desaturate"] doubleValue]>=.5?1:0;
    self.warmth=Clamp([d[@"warmth"] doubleValue]);self.matte=Clamp([d[@"matte"] doubleValue]);self.grain=Clamp([d[@"grain"] doubleValue]);self.dim=Clamp([d[@"dim"] doubleValue]);self.preset=[d[@"preset"] integerValue];
}
- (NSDictionary *)dictionary {return @{@"desaturate":@(self.desaturate),@"warmth":@(self.warmth),@"matte":@(self.matte),@"grain":@(self.grain),@"dim":@(self.dim),@"preset":@(self.preset)};}
@end

// One deterministic, stationary tile. The opacity controls its subtlety.
static CGImageRef GrainTile(void) {
    static CGImageRef image;
    if (image) return image;
    const size_t side = 256;
    NSMutableData *pixels = [NSMutableData dataWithLength:side * side];
    uint8_t *p = pixels.mutableBytes;
    uint32_t state = 0x7fc689ab;
    for (size_t i = 0; i < side * side; i++) {
        state ^= state << 13; state ^= state >> 17; state ^= state << 5;
        p[i] = (uint8_t)(state >> 24);
    }
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceGray();
    image = CGImageCreate(side, side, 8, 8, side, space, (CGBitmapInfo)kCGImageAlphaNone, provider, NULL, false, kCGRenderingIntentDefault);
    CGColorSpaceRelease(space); CGDataProviderRelease(provider);
    return image;
}

@interface GrainView : NSView
@end
@implementation GrainView
- (BOOL)isOpaque { return NO; }
- (void)drawRect:(NSRect)rect {
    CGContextRef ctx = NSGraphicsContext.currentContext.CGContext;
    CGFloat scale = self.window.backingScaleFactor ?: 2;
    CGFloat size = 256 / scale;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
    CGContextDrawTiledImage(ctx, CGRectMake(0, 0, size, size), GrainTile());
}
@end

// Save the native display state before applying any system-level changes.
typedef bool (*GrayQuery)(void);
typedef void (*GraySet)(bool);
static GrayQuery NativeGrayQuery(void) { return (GrayQuery)dlsym(RTLD_DEFAULT,"CGDisplayUsesForceToGray"); }
static GraySet NativeGraySet(void) { return (GraySet)dlsym(RTLD_DEFAULT,"CGDisplayForceToGray"); }

static NSString *DisplayKey(CGDirectDisplayID display) {
    CFUUIDRef uuid=CGDisplayCreateUUIDFromDisplayID(display);
    if(!uuid)return [NSString stringWithFormat:@"display-%u",display];
    NSString *key=CFBridgingRelease(CFUUIDCreateString(NULL,uuid));CFRelease(uuid);return key;
}
static NSString *ScreenKey(NSScreen *screen){return DisplayKey([screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue]);}
static PaperSettings *SettingsForDisplay(PaperSettings *base,NSDictionary *overrides,NSString *key){
    NSDictionary *override=overrides[key];if(!override)return base;
    NSMutableDictionary *values=[[base dictionary] mutableCopy];[values addEntriesFromDictionary:override];values[@"desaturate"]=@(base.desaturate);
    PaperSettings *result=[PaperSettings new];[result loadDictionary:values];return result;
}

static NSDictionary *CaptureDisplayState(void) {
    GrayQuery query=NativeGrayQuery();
    NSMutableArray *tables=[NSMutableArray array];
    for (NSScreen *screen in NSScreen.screens) {
        CGDirectDisplayID display=[screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
        uint32_t capacity=CGDisplayGammaTableCapacity(display), count=0;
        if (!capacity || capacity>65536) continue;
        NSMutableData *red=[NSMutableData dataWithLength:capacity*sizeof(CGGammaValue)];
        NSMutableData *green=[NSMutableData dataWithLength:capacity*sizeof(CGGammaValue)];
        NSMutableData *blue=[NSMutableData dataWithLength:capacity*sizeof(CGGammaValue)];
        CGError e=CGGetDisplayTransferByTable(display,capacity,red.mutableBytes,green.mutableBytes,blue.mutableBytes,&count);
        if (e!=kCGErrorSuccess || !count) continue;
        red.length=green.length=blue.length=count*sizeof(CGGammaValue);
        [tables addObject:@{@"display":@(display),@"count":@(count),@"red":red,@"green":green,@"blue":blue}];
    }
    return @{@"hasGray":@(query!=NULL && NativeGraySet()!=NULL), @"gray":@(query?query():false),@"tables":tables};
}

static BOOL SetGamma(NSDictionary *table, CGFloat warmth, CGFloat matte, CGFloat dim) {
    CGDirectDisplayID display=[table[@"display"] unsignedIntValue];
    if (!CGDisplayIsOnline(display)) return YES;
    uint32_t count=[table[@"count"] unsignedIntValue];
    NSData *red=table[@"red"], *green=table[@"green"], *blue=table[@"blue"];
    if (!count || count>65536 || red.length!=count*sizeof(CGGammaValue) || green.length!=red.length || blue.length!=red.length) return NO;
    NSMutableData *r=[red mutableCopy], *g=[green mutableCopy], *b=[blue mutableCopy];
    CGGammaValue *redValues=r.mutableBytes,*greenValues=g.mutableBytes,*blueValues=b.mutableBytes;
    CGFloat veil=.20*matte, shade=1-.55*dim;
    for (uint32_t i=0;i<count;i++) {
        redValues[i] = Clamp((redValues[i]*(1-veil)+.58*veil)*shade);
        greenValues[i] = Clamp((greenValues[i]*(1-.14*warmth)*(1-veil)+.56*veil)*shade);
        blueValues[i] = Clamp((blueValues[i]*(1-.36*warmth)*(1-veil)+.51*veil)*shade);
    }
    return CGSetDisplayTransferByTable(display,count,r.bytes,g.bytes,b.bytes)==kCGErrorSuccess;
}

static BOOL RestoreDisplayState(NSDictionary *state) {
    BOOL success=YES;
    GrayQuery query=NativeGrayQuery(); GraySet set=NativeGraySet();
    if ([state[@"hasGray"] boolValue] && query && set) {
        bool prior=[state[@"gray"] boolValue];
        if(query()!=prior)set(prior);
        success &= query()==prior;
    }
    for (NSDictionary *table in state[@"tables"]) success &= SetGamma(table,0,0,0);
    return success;
}

// A tiny independent child process restores saved settings if the utility exits unexpectedly.
static int RestoreWatchdog(NSString *snapshotPath) {
    @autoreleasepool {
        NSDictionary *snapshot=[NSDictionary dictionaryWithContentsOfFile:snapshotPath];
        if(!snapshot)return 1;
        NSData *message=[NSFileHandle.fileHandleWithStandardInput readDataToEndOfFile];
        NSString *command=[[NSString alloc] initWithData:message encoding:NSUTF8StringEncoding];
        BOOL success=[command isEqualToString:@"restored"] || RestoreDisplayState(snapshot);
        if(success)[[NSFileManager defaultManager] removeItemAtPath:snapshotPath error:nil];
        return success?0:1;
    }
}

@interface DisplaySession : NSObject
@property NSDictionary *snapshot;
@property NSTask *watchdog;
@property NSFileHandle *watchdogInput;
@property BOOL grayscaleAvailable;
@property BOOL warmthAvailable;
@property NSSet<NSString *> *nativeToneDisplays;
- (BOOL)begin;
- (void)apply:(PaperSettings *)settings overrides:(NSDictionary *)overrides;
- (void)end;
@end
@implementation DisplaySession
- (BOOL)begin {
    self.snapshot=CaptureDisplayState();
    self.grayscaleAvailable=[self.snapshot[@"hasGray"] boolValue];
    self.warmthAvailable=[self.snapshot[@"tables"] count]>0;
    NSString *path=[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"paperwash-%@.plist",NSUUID.UUID.UUIDString]];
    if (![self.snapshot writeToFile:path atomically:YES]) { self.grayscaleAvailable=NO;self.warmthAvailable=NO;self.snapshot=nil;return NO; }
    self.watchdog=[NSTask new];
    self.watchdog.launchPath=NSBundle.mainBundle.executablePath;
    self.watchdog.arguments=@[@"--restore-watchdog",path];
    NSPipe *pipe=[NSPipe pipe]; self.watchdog.standardInput=pipe;self.watchdogInput=pipe.fileHandleForWriting;
    @try { [self.watchdog launch]; }
    @catch (NSException *e) {
        NSLog(@"Paperwash: display restoration helper unavailable: %@",e.reason);
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
        self.snapshot=nil;self.watchdog=nil;self.watchdogInput=nil;self.grayscaleAvailable=NO;self.warmthAvailable=NO;
        return NO;
    }
    return YES;
}
- (void)apply:(PaperSettings *)settings overrides:(NSDictionary *)overrides {
    if(!self.snapshot)return;
    GraySet set=NativeGraySet();GrayQuery query=NativeGrayQuery();
    if (self.grayscaleAvailable && set && query) {
        bool gray=settings.desaturate>=0.5;
        if(query()!=gray)set(gray);
        if(query()!=gray)self.grayscaleAvailable=NO;
    }
    NSMutableSet *applied=[NSMutableSet set];
    for(NSDictionary *table in self.snapshot[@"tables"]){
        NSString *key=DisplayKey([table[@"display"] unsignedIntValue]);PaperSettings *tone=SettingsForDisplay(settings,overrides,key);
        if(SetGamma(table,tone.warmth,tone.matte,tone.dim))[applied addObject:key];
    }
    self.nativeToneDisplays=applied;self.warmthAvailable=applied.count>0;
}
- (void)end {
    if(!self.snapshot)return;
    BOOL restored=RestoreDisplayState(self.snapshot);
    @try {
        if(restored)[self.watchdogInput writeData:[@"restored" dataUsingEncoding:NSUTF8StringEncoding]];
        [self.watchdogInput closeFile];
    } @catch(NSException *e) { NSLog(@"Paperwash restore helper: %@",e.reason); }
    if(self.watchdog.running)[self.watchdog waitUntilExit];
    if(!restored && self.watchdog.terminationStatus!=0)NSLog(@"Paperwash could not fully restore display state. Restart or select your display profile in System Settings.");
    self.snapshot=nil;self.watchdog=nil;self.watchdogInput=nil;
}
@end

// The grain overlay is stationary. Matte and dimming use it only when native gamma is unavailable.
// Overlays never intercept pointer events or sample another app.
@interface PaperSurface : NSView
@property CALayer *veil;
@property CALayer *dimming;
@property GrainView *grainView;
- (void)apply:(PaperSettings *)settings nativeTones:(BOOL)nativeTones;
@end
@implementation PaperSurface
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.wantsLayer=YES;
    self.layer.masksToBounds=YES;
    self.veil=[CALayer layer];
    self.dimming=[CALayer layer];
    [self.layer addSublayer:self.veil];
    [self.layer addSublayer:self.dimming];
    self.grainView=[[GrainView alloc] initWithFrame:self.bounds];
    self.grainView.wantsLayer=YES;
    self.grainView.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    [self addSubview:self.grainView];
    return self;
}
- (BOOL)isOpaque { return NO; }
- (void)layout {
    [super layout];
    [CATransaction begin];[CATransaction setDisableActions:YES];
    self.veil.frame=self.bounds;self.dimming.frame=self.bounds;
    [CATransaction commit];
}
- (void)apply:(PaperSettings *)s nativeTones:(BOOL)nativeTones {
    [CATransaction begin];[CATransaction setDisableActions:YES];
    self.veil.backgroundColor=RGB(.58,.56,.51,nativeTones?0:.20*s.matte).CGColor;
    self.dimming.backgroundColor=RGB(0,0,0,nativeTones?0:.55*s.dim).CGColor;
    self.grainView.alphaValue=.10*s.grain;
    [CATransaction commit];
    [self setNeedsLayout:YES];[self layoutSubtreeIfNeeded];
}
@end

@interface OverlayWindow : NSWindow
@property NSString *displayKey;
@end
@implementation OverlayWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface PaperController : NSObject
@property NSMutableArray<OverlayWindow *> *windows;
@property BOOL enabled;
@property BOOL saturationAvailable;
@property BOOL warmthAvailable;
@property DisplaySession *displaySession;
@property BOOL overlaysSuspended;
@property PaperSettings *settings;
@property NSDictionary *overrides;
- (instancetype)initWithSettings:(PaperSettings *)settings;
- (void)setActive:(BOOL)active;
- (void)refresh;
- (void)rebuild;
- (void)setOverlaySuspended:(BOOL)suspended;
@end
@implementation PaperController
- (instancetype)initWithSettings:(PaperSettings *)settings {
    if ((self = [super init])) {
        self.settings = settings;
        self.windows = [NSMutableArray array];
        self.saturationAvailable = NativeGrayQuery()!=NULL && NativeGraySet()!=NULL;
        self.warmthAvailable = YES;
        self.displaySession = [DisplaySession new];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screenChanged:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
        [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self selector:@selector(screenChanged:) name:NSWorkspaceDidWakeNotification object:nil];
    }
    return self;
}
- (void)screenChanged:(NSNotification *)note { if (self.enabled) [self rebuild]; }
- (void)clearWindows {
    for (OverlayWindow *w in self.windows) { [w orderOut:nil]; [w close]; }
    [self.windows removeAllObjects];
}
- (void)setActive:(BOOL)active {
    if (active == self.enabled) return;
    self.enabled = active;
    if (active) [self rebuild]; else { [self clearWindows]; [self.displaySession end]; }
}
- (void)rebuild {
    [self clearWindows];
    [self.displaySession end];
    [self.displaySession begin];
    [self.displaySession apply:self.settings overrides:self.overrides];
    self.saturationAvailable=self.displaySession.grayscaleAvailable;
    self.warmthAvailable=self.displaySession.warmthAvailable;
    for (NSScreen *screen in NSScreen.screens) {
        OverlayWindow *window = [[OverlayWindow alloc] initWithContentRect:screen.frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO screen:screen];
        window.releasedWhenClosed = NO;
        window.opaque = NO;
        window.backgroundColor = NSColor.clearColor;
        window.hasShadow = NO;
        window.ignoresMouseEvents = YES;
        window.hidesOnDeactivate = NO;
        window.level = NSScreenSaverWindowLevel - 1;
        window.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
        [window setFrame:screen.frame display:NO];
        PaperSurface *surface = [[PaperSurface alloc] initWithFrame:NSMakeRect(0,0,screen.frame.size.width,screen.frame.size.height)];
        window.contentView=surface;window.displayKey=ScreenKey(screen);
        [surface apply:SettingsForDisplay(self.settings,self.overrides,window.displayKey) nativeTones:[self.displaySession.nativeToneDisplays containsObject:window.displayKey]];
        if(!self.overlaysSuspended)[window orderFrontRegardless];
        [self.windows addObject:window];
    }
}
- (void)setOverlaySuspended:(BOOL)suspended {
    self.overlaysSuspended=suspended;
    for(OverlayWindow *window in self.windows){if(suspended)[window orderOut:nil];else[window orderFrontRegardless];}
}
- (void)refresh {
    if(!self.enabled)return;
    [self.displaySession apply:self.settings overrides:self.overrides];
    self.saturationAvailable=self.displaySession.grayscaleAvailable;
    self.warmthAvailable=self.displaySession.warmthAvailable;
    for (OverlayWindow *window in self.windows) [(PaperSurface *)window.contentView apply:SettingsForDisplay(self.settings,self.overrides,window.displayKey) nativeTones:[self.displaySession.nativeToneDisplays containsObject:window.displayKey]];
}
@end

// The preview uses the same color model as the display overlay on a small sample.
@interface PreviewView : NSView
@property PaperSettings *settings;
@property BOOL enabled;
@end
@implementation PreviewView
- (NSColor *)transform:(NSColor *)input {
    if (!self.enabled) return input;
    NSColor *c=[input colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    CGFloat r=c.redComponent,g=c.greenComponent,b=c.blueComponent;
    CGFloat l=.2126*r+.7152*g+.0722*b;
    PaperSettings *s=self.settings;
    CGFloat a=s.desaturate,v=s.matte*.20,d=1-.55*s.dim;
    return RGB(((r+(l-r)*a)*(1-v)+.58*v)*d,
               ((g+(l-g)*a)*(1-.14*s.warmth)*(1-v)+.56*v)*d,
               ((b+(l-b)*a)*(1-.36*s.warmth)*(1-v)+.51*v)*d,1);
}
- (void)fill:(NSRect)rect color:(NSColor *)color radius:(CGFloat)radius {
    [[self transform:color] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius] fill];
}
- (void)drawText:(NSString *)text at:(NSPoint)point size:(CGFloat)size font:(NSString *)name color:(NSColor *)color {
    NSFont *font=[NSFont fontWithName:name size:size] ?: [NSFont systemFontOfSize:size];
    [text drawAtPoint:point withAttributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:[self transform:color]}];
}
- (void)drawRect:(NSRect)dirty {
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    NSRect rect=NSInsetRect(self.bounds,.5,.5);
    NSBezierPath *path=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:13 yRadius:13];
    [[self transform:RGB(.99,.99,.99,1)] setFill];[path fill];
    [NSGraphicsContext saveGraphicsState];[path addClip];
    [self fill:NSMakeRect(0,h-30,w,30) color:RGB(.93,.93,.93,1) radius:0];
    NSArray *lights=@[RGB(.35,.35,.35,1),RGB(.54,.54,.54,1),RGB(.72,.72,.72,1)];
    for(NSInteger i=0;i<3;i++){[[self transform:lights[i]] setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(15+i*15,h-19,8,8)] fill];}
    [self drawText:@"A morning note" at:NSMakePoint(w/2-43,h-22) size:10 font:@"HelveticaNeue-Medium" color:Muted()];
    // An original editorial sample lets color, white point and reading contrast show through.
    [self drawText:@"FIELD NOTES" at:NSMakePoint(24,h-64) size:10 font:@"HelveticaNeue-Medium" color:RGB(.30,.30,.30,1)];
    [self drawText:@"A quieter screen." at:NSMakePoint(24,h-103) size:29 font:@"Georgia" color:Ink()];
    [self drawText:@"A little space to read, think and write." at:NSMakePoint(25,h-128) size:12 font:@"HelveticaNeue" color:Muted()];
    [self fill:NSMakeRect(24,h-144,w-48,1) color:RGB(.82,.82,.82,1) radius:0];
    CGFloat cardY=25, cardH=h-182;
    if(cardH>10){
        CGFloat chartW=150;
        [self fill:NSMakeRect(24,cardY,chartW,cardH) color:RGB(.94,.94,.94,1) radius:8];
        [self drawText:@"Palette" at:NSMakePoint(36,cardY+cardH-22) size:11 font:@"HelveticaNeue-Medium" color:Ink()];
        CGFloat swatchW=(chartW-28)/5;
        NSArray *palette=@[RGB(.12,.12,.12,1),RGB(.30,.30,.30,1),RGB(.50,.50,.50,1),RGB(.70,.70,.70,1),RGB(.90,.90,.90,1)];
        for(NSInteger i=0;i<5;i++) [self fill:NSMakeRect(36+i*swatchW,cardY+13,swatchW-4,cardH-41) color:palette[i] radius:3];
        CGFloat sampleX=194;
        [self drawText:@"A page feels calmer when" at:NSMakePoint(sampleX,cardY+cardH-20) size:13 font:@"Georgia" color:Ink()];
        [self drawText:@"the words have room to breathe." at:NSMakePoint(sampleX,cardY+cardH-40) size:13 font:@"Georgia" color:Ink()];
    }
    if(self.enabled && self.settings.grain>0){CGContextRef ctx=NSGraphicsContext.currentContext.CGContext;CGContextSetAlpha(ctx,self.settings.grain*.10);CGContextDrawTiledImage(ctx,CGRectMake(0,0,128,128),GrainTile());}
    [NSGraphicsContext restoreGraphicsState];[RGB(.84,.84,.84,1) setStroke];[path stroke];
}
@end

static NSTextField *Label(NSString *text, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *label=[NSTextField labelWithString:text];label.font=[NSFont systemFontOfSize:size weight:weight];label.textColor=color;return label;
}
static NSTextField *AddLabel(NSView *view,NSString *text,CGFloat size,NSFontWeight weight,NSColor *color,NSRect frame) {
    NSTextField *label=Label(text,size,weight,color);label.frame=frame;[view addSubview:label];return label;
}
static NSView *Card(NSView *parent,NSRect frame) {
    NSView *view=[[NSView alloc]initWithFrame:frame];view.wantsLayer=YES;
    view.layer.backgroundColor=RGB(1,1,1,1).CGColor;view.layer.cornerRadius=15;
    view.layer.borderWidth=1;view.layer.borderColor=RGB(.89,.89,.89,1).CGColor;
    [parent addSubview:view];return view;
}

@interface PaperButton:NSButton
@property BOOL primary;
@end
@implementation PaperButton
- (void)drawRect:(NSRect)dirty {
    NSRect rect=NSInsetRect(self.bounds,.5,.5);
    NSBezierPath *path=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:9 yRadius:9];
    BOOL selected=self.state==NSControlStateValueOn || self.primary;
    NSColor *background=selected?RGB(.10,.10,.10,1):RGB(.97,.97,.97,1);
    if(self.highlighted)background=selected?RGB(.24,.24,.24,1):RGB(.90,.90,.90,1);
    if(!self.enabled)background=RGB(.92,.92,.92,1);
    [background setFill];[path fill];
    if(!selected){[RGB(.83,.83,.83,1) setStroke];[path stroke];}
    NSColor *foreground=selected?NSColor.whiteColor:Ink();
    if(!self.enabled)foreground=Muted();
    NSDictionary *attrs=@{NSFontAttributeName:self.font?:[NSFont systemFontOfSize:13 weight:NSFontWeightMedium],NSForegroundColorAttributeName:foreground};
    NSSize size=[self.title sizeWithAttributes:attrs];
    [self.title drawAtPoint:NSMakePoint((NSWidth(rect)-size.width)/2,(NSHeight(rect)-size.height)/2) withAttributes:attrs];
}
@end
static PaperButton *ActionButton(NSView *view,NSString *title,id target,SEL action,NSRect frame,BOOL primary) {
    PaperButton *button=[[PaperButton alloc]initWithFrame:frame];button.title=title;button.target=target;button.action=action;
    button.bordered=NO;button.primary=primary;button.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    [view addSubview:button];return button;
}

#import "StudioUI.h"

static NSInteger const TabDisplay=0,TabFocus=1,TabScreenTime=2,TabAutomation=3,TabInsights=4;

@interface AppDelegate : NSObject <NSApplicationDelegate,NSWindowDelegate,NSMenuDelegate>
@property WorkspaceData *data;
@property PaperSettings *settings;
@property PaperController *paper;
@property NSWindow *window;
@property NSStatusItem *status;
@property NSMenu *menu;
@property NSView *root;
@property NSInteger tab;
@property NSString *monitorKey;
@property BOOL workspaceEngaged;
@property BOOL paperRequested;
@property NSDate *pauseUntil;
@property BOOL screenLocked;
@property BOOL screensSleeping;
@property BOOL keepLocked;
@property BOOL resumeOnLaunch;
@property NSString *scheduleMatch;
@property NSDate *lastAutomation;
@property NSInteger focusPhase;
@property NSDate *focusEnd;
@property NSDate *cooldownUntil;
@property BOOL paperWasOn;
@property NSDictionary *lockedApp;
@property BOOL appLockActive,appLockReady;
@property NSDate *appLockEnd;
@property NSInteger guidedMinutes;
@property PWFocusShield *shield;
@property PWInputGuard *inputGuard;
@property BOOL enhancedRequested,protectLimits,authenticating,previewShield;
@property BOOL testingRestrictions;
@property NSDate *previewUntil;
@property LAContext *authContext;
@property NSString *blockedIdentifier;
@property NSRunningApplication *blockedApplication;
@property NSMutableDictionary<NSString *,NSDate *> *emergencyOverrides;
@property NSTextField *guardStatus,*guidedDurationField,*screenTimeOverview;
@property PaperButton *guardButton;
@property NSMutableDictionary<NSString *,NSTextField *> *limitUsageLabels;
@property NSMutableDictionary<NSString *,NSTextField *> *limitStatusLabels;
@property NSTimer *timer;
@property NSDate *lastTick;
@property NSInteger tickCount;
@property NSRunningApplication *lastAllowedApp;
@property NSString *lastBlockedID;
@property NSDate *lastBlockedDate;
@property EventHotKeyRef paperKey,lockKey,colorKey;
@property EventHandlerRef hotkeyHandler;
@property NSTextField *displayStatus,*sessionStatus,*clockLabel,*focusNote,*browserStatus,*lockLabel,*sidebarStatus,*limitText,*insightFocus,*insightSessions,*insightDistractions,*insightWeekly;
@property PaperButton *paperButton,*pauseButton,*focusButton,*appLockButton,*appLockChoose,*strictButton,*monitorToggle;
@property NSMutableArray<NSSlider *> *sliders;
@property NSMutableArray<NSTextField *> *values;
@property NSArray<PaperButton *> *presetButtons;
@property PreviewView *preview;
@property NSTextField *focusMinutesField,*breakMinutesField,*cooldownField,*scheduleStartField,*scheduleEndField,*goalDayField,*goalWeekField;
@property NSTextView *domainsField;
@property NSPopUpButton *appModeChoice,*webModeChoice,*displayChoice;
@property WeekChart *weekChart;
@property NSView *usageList;
- (void)togglePaper:(id)sender;
- (void)temporaryColor:(id)sender;
- (void)toggleAppLock:(id)sender;
@end
static OSStatus StudioHotkey(EventHandlerCallRef call,EventRef event,void *context){
    EventHotKeyID identifier={0};GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(identifier),NULL,&identifier);
    AppDelegate *delegate=(__bridge AppDelegate *)context;
    dispatch_async(dispatch_get_main_queue(),^{if(identifier.id==1)[delegate togglePaper:nil];else if(identifier.id==2)[delegate toggleAppLock:nil];else if(identifier.id==3)[delegate temporaryColor:nil];});return noErr;
}
@implementation AppDelegate
- (NSMutableDictionary *)profile{return self.data.selected;}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.data=[WorkspaceData new];[self.data load];self.settings=[PaperSettings new];
    self.paper=[[PaperController alloc]initWithSettings:self.settings];self.tab=TabDisplay;
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    self.keepLocked=[defaults objectForKey:@"keepPaperLocked"]?[defaults boolForKey:@"keepPaperLocked"]:YES;
    self.resumeOnLaunch=[defaults boolForKey:@"resumeWorkspace"];
    self.lockedApp=[defaults dictionaryForKey:@"lockedApp"];
    self.guidedMinutes=[defaults integerForKey:@"guidedMinutes"];if(self.guidedMinutes<1)self.guidedMinutes=25;
    self.protectLimits=[defaults objectForKey:@"protectScreenTime"]?[defaults boolForKey:@"protectScreenTime"]:YES;
    self.enhancedRequested=[defaults boolForKey:@"enhancedScreenTime"];
    self.emergencyOverrides=[NSMutableDictionary dictionary];self.shield=[PWFocusShield new];self.inputGuard=[PWInputGuard new];
    __weak AppDelegate *weakSelf=self;
    self.shield.onReturn=^{[weakSelf returnFromShield];};self.shield.onEmergency=^{[weakSelf emergencyAccess];};
    self.inputGuard.shouldSuppress=^BOOL{AppDelegate *strongSelf=weakSelf;if(!strongSelf||strongSelf.screenLocked||strongSelf.authenticating)return NO;NSRunningApplication *app=NSWorkspace.sharedWorkspace.frontmostApplication;return app.activationPolicy==NSApplicationActivationPolicyRegular&&[strongSelf shouldBlock:app.bundleIdentifier];};
    self.inputGuard.onBlockedInput=^{[weakSelf enforceAppRules:NSWorkspace.sharedWorkspace.frontmostApplication];};
    if(self.enhancedRequested)[self.inputGuard start];
    self.workspaceEngaged=self.resumeOnLaunch;self.paperRequested=self.resumeOnLaunch && [self.profile[@"paperEnabled"] boolValue];
    self.status=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];self.menu=[NSMenu new];self.menu.delegate=self;self.status.menu=self.menu;
    self.window=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,1110,730) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    self.window.title=@"Paperwash";self.window.backgroundColor=NSColor.whiteColor;self.window.releasedWhenClosed=NO;self.window.delegate=self;self.window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];self.window.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace;[self.window center];
    [self applyAppearance];[self buildStudio];
    EventTypeSpec spec={kEventClassKeyboard,kEventHotKeyPressed};
    if(InstallApplicationEventHandler(StudioHotkey,1,&spec,(__bridge void *)self,&_hotkeyHandler)==noErr){
        EventHotKeyID a={'PWsh',1},b={'PWsh',2},c={'PWsh',3};RegisterEventHotKey(kVK_ANSI_P,controlKey|optionKey,a,GetApplicationEventTarget(),0,&_paperKey);RegisterEventHotKey(kVK_ANSI_L,controlKey|optionKey,b,GetApplicationEventTarget(),0,&_lockKey);RegisterEventHotKey(kVK_ANSI_C,controlKey|optionKey,c,GetApplicationEventTarget(),0,&_colorKey);
    }
    NSNotificationCenter *workspace=NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(applicationActivated:) name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [workspace addObserver:self selector:@selector(applicationActivated:) name:NSWorkspaceDidLaunchApplicationNotification object:nil];
    [workspace addObserver:self selector:@selector(screenSleep:) name:NSWorkspaceScreensDidSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(screenWake:) name:NSWorkspaceScreensDidWakeNotification object:nil];
    [workspace addObserver:self selector:@selector(screenSleep:) name:NSWorkspaceWillSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(screenWake:) name:NSWorkspaceDidWakeNotification object:nil];
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(screenDidLock:) name:@"com.apple.screenIsLocked" object:nil];
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(screenDidUnlock:) name:@"com.apple.screenIsUnlocked" object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(displayChanged:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
    self.lastTick=NSDate.date;self.timer=[NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    NSArray *arguments=NSProcessInfo.processInfo.arguments;
    NSUInteger renderIndex=[arguments indexOfObject:@"--render-preview"];
    if(renderIndex!=NSNotFound&&renderIndex+1<arguments.count){[self renderPreview:arguments[renderIndex+1]];return;}
    NSUInteger restrictionTestIndex=[arguments indexOfObject:@"--restriction-self-test"];
    if(restrictionTestIndex!=NSNotFound&&restrictionTestIndex+1<arguments.count){[self runRestrictionSelfTest:arguments[restrictionTestIndex+1]];return;}
    [self publishWebsitePolicy];
    if([arguments containsObject:@"--self-test"]){[self runSelfTest];return;}
    if([arguments containsObject:@"--shield-self-test"]){[self runShieldSelfTest];return;}
    if(![NSProcessInfo.processInfo.arguments containsObject:@"--quiet"])dispatch_async(dispatch_get_main_queue(),^{[self showStudio:nil];});
    [self evaluateSchedule];
}
- (void)renderPreview:(NSString *)directory {
    [self.timer invalidate];self.paperRequested=NO;[self.paper setActive:NO];
    self.data.workspaces=[@[PWWorkspace(@"Study",@"book.closed",0,YES),PWWorkspace(@"Writing",@"pencil.line",1,YES),PWWorkspace(@"Coding",@"terminal",0,YES),PWWorkspace(@"Night",@"moon",2,YES),PWWorkspace(@"Creative",@"sparkle",0,NO)] mutableCopy];self.data.selectedID=self.data.workspaces.firstObject[@"id"];self.data.activity=[NSMutableDictionary dictionary];self.data.limits=[NSMutableArray array];self.lockedApp=nil;self.resumeOnLaunch=NO;self.keepLocked=YES;self.data.dailyGoal=120;self.data.weeklyGoal=600;self.data.tracking=YES;
    NSMutableDictionary *p=self.profile;p[@"appearance"]=@{@"desaturate":@1,@"warmth":@0,@"matte":@.21,@"grain":@.22,@"dim":@.07,@"preset":@0};p[@"apps"]=@[@{@"id":@"com.google.Chrome",@"name":@"Google Chrome"},@{@"id":@"com.apple.Preview",@"name":@"Preview"},@{@"id":@"com.apple.Notes",@"name":@"Notes"}];p[@"appMode"]=@2;p[@"domains"]=@[@"google.com",@"example.org"];p[@"webMode"]=@2;p[@"autoApps"]=@[];p[@"monitors"]=@{};
    for(NSInteger i=0;i<7;i++){NSDate *date=[NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitDay value:i-6 toDate:NSDate.date options:0];NSMutableDictionary *day=[self.data dayForDate:date];day[@"focus"]=@((35+i*9+(i%3)*20)*60);if(i==6){day[@"sessions"]=@3;day[@"interruptions"]=@2;day[@"apps"]=@{@"chrome":@{@"name":@"Google Chrome",@"seconds":@5100},@"notes":@{@"name":@"Notes",@"seconds":@1800},@"preview":@{@"name":@"Preview",@"seconds":@1260}};}}
    [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
    self.data.limits=[@[[ @{@"id":@"example.social",@"name":@"Social",@"minutes":@20,@"enabled":@YES,@"scheduleEnabled":@NO,@"temporaryUntil":@0} mutableCopy],[@{@"id":@"example.video",@"name":@"Video",@"minutes":@45,@"enabled":@YES,@"scheduleEnabled":@YES,@"blockedStart":@"22:00",@"blockedEnd":@"07:00"} mutableCopy]] mutableCopy];self.data.limitUsage=[@{PWDateKey(NSDate.date):@{@"example.social":@1200,@"example.video":@720}} mutableCopy];
    NSArray *names=@[@"appearance",@"focus",@"screen-time",@"automation",@"insights"];
    for(NSInteger i=0;i<5;i++){
        self.tab=i;[self buildStudio];[self.root layoutSubtreeIfNeeded];[self.root displayIfNeeded];
        NSBitmapImageRep *rep=[self.root bitmapImageRepForCachingDisplayInRect:self.root.bounds];[self.root cacheDisplayInRect:self.root.bounds toBitmapImageRep:rep];
        NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];[png writeToFile:[directory stringByAppendingPathComponent:[names[i] stringByAppendingString:@".png"]] atomically:YES];
    }
    [self.shield showApp:@"Example app" reason:@"Daily limit reached" until:[NSDate dateWithTimeIntervalSinceNow:90*60] returnTitle:@"Return to your workspace"];
    NSView *shieldView=self.shield.windows.firstObject.contentView;[shieldView layoutSubtreeIfNeeded];[shieldView displayIfNeeded];NSBitmapImageRep *shieldRep=[shieldView bitmapImageRepForCachingDisplayInRect:shieldView.bounds];[shieldView cacheDisplayInRect:shieldView.bounds toBitmapImageRep:shieldRep];[[shieldRep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[directory stringByAppendingPathComponent:@"shield.png"] atomically:YES];[self.shield dismiss];
    exit(0);
}
- (void)runRestrictionSelfTest:(NSString *)path {
    self.testingRestrictions=YES;[self.timer invalidate];self.workspaceEngaged=NO;self.paperRequested=NO;[self.paper setActive:NO];self.data.activity=[NSMutableDictionary dictionary];self.data.limitUsage=[NSMutableDictionary dictionary];self.data.tracking=NO;
    NSURL *url=[NSURL fileURLWithPath:path];NSDictionary *record=PWAppRecord(url);if(!record){NSLog(@"Missing disposable test application");exit(1);}
    NSMutableDictionary *limit=[record mutableCopy];limit[@"minutes"]=@0;limit[@"enabled"]=@YES;limit[@"temporaryUntil"]=@([NSDate.date timeIntervalSince1970]+30);self.data.limits=[@[limit] mutableCopy];
    NSWorkspaceOpenConfiguration *configuration=[NSWorkspaceOpenConfiguration configuration];configuration.activates=YES;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:url configuration:configuration completionHandler:^(NSRunningApplication *application,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
        if(error||!application){NSLog(@"Probe app launch failed: %@",error);exit(1);}
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.8*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            BOOL activationTriggered=self.shield.visible&&[self.blockedIdentifier isEqualToString:record[@"id"]];if(!activationTriggered)[self enforceAppRules:application];
            BOOL key=NO;for(NSWindow *window in self.shield.windows)key|=window.keyWindow;BOOL ownFront=[NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier isEqualToString:PaperwashBundleID];BOOL first=self.shield.visible&&[self.blockedIdentifier isEqualToString:record[@"id"]]&&key&&ownFront;NSLog(@"Probe restricted on activation notification=%d, shield=%d, app hidden=%d, shield key=%d, Paperwash frontmost=%d, active=%d",activationTriggered,first,application.hidden,key,ownFront,NSApp.active);
            self.lastAllowedApp=nil;[self returnFromShield];BOOL returned=!self.shield.visible;
            [application unhide];[application activateWithOptions:NSApplicationActivateIgnoringOtherApps];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.8*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
                BOOL reactivationTriggered=self.shield.visible&&[self.blockedIdentifier isEqualToString:record[@"id"]];if(!reactivationTriggered)[self enforceAppRules:application];BOOL reblocked=self.shield.visible;BOOL reblockKey=NO;for(NSWindow *window in self.shield.windows)reblockKey|=window.keyWindow;reblocked &= reblockKey;
                limit[@"temporaryUntil"]=@0;[self refreshShield];BOOL expired=!self.shield.visible&&![self shouldBlock:record[@"id"]];[application terminate];[self.shield dismiss];
                NSLog(@"Probe reactivation notification=%d; return=%d; reblocked=%d; expiry release=%d",reactivationTriggered,returned,reblocked,expired);BOOL result=first&&returned&&reblocked&&expired&&activationTriggered&&reactivationTriggered;NSLog(@"Paperwash app restriction integration: %@",result?@"PASS":@"FAIL");exit(result?0:1);
            });
        });
    });}];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(12*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self.shield dismiss];for(NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:record[@"id"]])[app terminate];NSLog(@"Restriction probe timed out");exit(1);});
}
- (void)runShieldSelfTest {
    [self.timer invalidate];[self.paper setActive:NO];NSApplicationPresentationOptions previous=NSApp.presentationOptions;
    [self.shield showApp:@"Example app" reason:@"Daily limit reached" until:[NSDate dateWithTimeIntervalSinceNow:2] returnTitle:@"Return to your workspace"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        BOOL valid=self.shield.visible&&self.shield.windows.count==NSScreen.screens.count;
        for(NSWindow *window in self.shield.windows){BOOL covered=window.visible&&!window.ignoresMouseEvents&&window.opaque&&window.level>NSScreenSaverWindowLevel-3;NSLog(@"Shield window visible=%d ignoresMouseEvents=%d opaque=%d level=%ld frame=%@",window.visible,window.ignoresMouseEvents,window.opaque,(long)window.level,NSStringFromRect(window.frame));valid &= covered;}
        NSUInteger activeOptions=NSApp.presentationOptions;[self.shield dismiss];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{BOOL restored=NSApp.presentationOptions==previous;BOOL result=valid&&!self.shield.visible&&restored;NSLog(@"Paperwash shield self-test: %@ (presentation before %lu, during %lu, restored %lu)",result?@"PASS — fullscreen click-blocking windows, presentation restoration":@"FAIL",(unsigned long)previous,(unsigned long)activeOptions,(unsigned long)NSApp.presentationOptions);exit(result?0:1);});
    });
}
- (void)runSelfTest {
    BOOL requested=self.paperRequested;self.paperRequested=YES;[self applyAppearance];
    BOOL valid=self.paper.enabled&&self.paper.windows.count==NSScreen.screens.count&&self.paper.saturationAvailable&&self.paper.warmthAvailable;
    [self.paper setOverlaySuspended:YES];valid &= self.paper.overlaysSuspended;[self.paper setOverlaySuspended:NO];
    valid &= PWAppBlocked(2,@[@{@"id":@"allowed"}],@"other") && !PWAppBlocked(2,@[@{@"id":@"allowed"}],@"allowed");
    valid &= [PWNormalizeDomains(@"https://google.com/search, *.example.org") isEqual:@[@"google.com",@"example.org"]];
    valid &= PWValidTime(@"23:59")&&!PWValidTime(@"24:00");
    [self.paper setActive:NO];self.paperRequested=requested;
    valid &= !self.paper.enabled && !self.paper.windows.count;
    NSLog(@"Paperwash self-test: %@",valid?@"PASS — display restoration, workspace rules, domain parser, schedule validation":@"FAIL");exit(valid?0:1);
}
- (void)showStudio:(id)sender {[NSApp activateIgnoringOtherApps:YES];[self.window makeKeyAndOrderFront:nil];[self updateLiveUI];}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {[self showStudio:nil];return YES;}
- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];NSMenuItem *open=[[NSMenuItem alloc]initWithTitle:@"Open Paperwash" action:@selector(showStudio:) keyEquivalent:@""];open.target=self;[menu addItem:open];[menu addItem:NSMenuItem.separatorItem];
    for(NSMutableDictionary *profile in self.data.workspaces){NSMenuItem *item=[[NSMenuItem alloc]initWithTitle:profile[@"name"] action:@selector(selectWorkspace:) keyEquivalent:@""];item.target=self;item.representedObject=profile[@"id"];item.state=[profile[@"id"] isEqualToString:self.data.selectedID]?NSControlStateValueOn:NSControlStateValueOff;item.enabled=YES;[menu addItem:item];}
    [menu addItem:NSMenuItem.separatorItem];
    for(NSArray *action in @[@[self.paperRequested?@"Turn paper mode off":@"Turn paper mode on",NSStringFromSelector(@selector(togglePaper:))],@[self.pauseUntil?@"Resume paper appearance":@"Show true color for 30 seconds",NSStringFromSelector(@selector(temporaryColor:))],@[self.focusPhase?@"End focus session":@"Start focus session",NSStringFromSelector(@selector(toggleFocus:))],@[self.appLockActive?@"Unlock apps":@"Lock to selected app",NSStringFromSelector(@selector(toggleAppLock:))],@[@"Screen Time",NSStringFromSelector(@selector(openScreenTime:))],@[@"Quit Paperwash",NSStringFromSelector(@selector(quit:))]]){
        NSMenuItem *item=[[NSMenuItem alloc]initWithTitle:action[0] action:NSSelectorFromString(action[1]) keyEquivalent:@""];item.target=self;[menu addItem:item];
    }
}
- (void)buildStudio {
    self.root=[[NSView alloc]initWithFrame:NSMakeRect(0,0,1110,730)];self.root.wantsLayer=YES;self.root.layer.backgroundColor=Gray(.975).CGColor;self.window.contentView=self.root;
    self.domainsField=nil;self.focusMinutesField=nil;self.breakMinutesField=nil;self.cooldownField=nil;self.scheduleStartField=nil;self.scheduleEndField=nil;self.guardStatus=nil;self.guardButton=nil;self.screenTimeOverview=nil;self.guidedDurationField=nil;self.limitUsageLabels=nil;self.limitStatusLabels=nil;self.limitText=nil;self.displayStatus=nil;self.sessionStatus=nil;self.clockLabel=nil;self.focusNote=nil;self.browserStatus=nil;self.lockLabel=nil;self.focusButton=nil;self.appLockButton=nil;self.appLockChoose=nil;self.insightFocus=nil;self.insightSessions=nil;self.insightDistractions=nil;self.insightWeekly=nil;self.weekChart=nil;self.usageList=nil;self.sliders=nil;self.preview=nil;
    NSView *sidebar=[[NSView alloc]initWithFrame:NSMakeRect(0,0,228,730)];sidebar.wantsLayer=YES;sidebar.layer.backgroundColor=Gray(.93).CGColor;[self.root addSubview:sidebar];
    NSTextField *wordmark=AddLabel(sidebar,@"paperwash.",30,NSFontWeightBold,Ink(),NSMakeRect(22,679,203,39));wordmark.font=[NSFont fontWithName:@"Georgia-Bold" size:29]?:wordmark.font;
    AddLabel(sidebar,@"WORKSPACES",10,NSFontWeightSemibold,Muted(),NSMakeRect(23,624,185,15));
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(14,192,200,420)];scroll.drawsBackground=NO;scroll.hasVerticalScroller=YES;scroll.autohidesScrollers=YES;
    CGFloat contentHeight=MAX(420,self.data.workspaces.count*48);NSView *list=[[NSView alloc]initWithFrame:NSMakeRect(0,0,195,contentHeight)];scroll.documentView=list;[sidebar addSubview:scroll];
    for(NSInteger i=0;i<(NSInteger)self.data.workspaces.count;i++){
        NSDictionary *profile=self.data.workspaces[i];WorkspaceButton *button=[[WorkspaceButton alloc]initWithFrame:NSMakeRect(0,contentHeight-46-i*48,195,43)];button.bordered=NO;button.title=profile[@"name"];button.symbol=profile[@"icon"];button.target=self;button.action=@selector(selectWorkspace:);button.tag=i;button.state=[profile[@"id"] isEqualToString:self.data.selectedID];[list addSubview:button];
    }
    [scroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,contentHeight-420))];[scroll reflectScrolledClipView:scroll.contentView];
    ActionButton(sidebar,@"+  New workspace",self,@selector(addWorkspace:),NSMakeRect(18,143,192,35),NO);
    RuleLine(sidebar,NSMakeRect(21,124,186,1));
    self.sidebarStatus=AddLabel(sidebar,@"Ready",12,NSFontWeightMedium,Muted(),NSMakeRect(22,95,186,20));
    ActionButton(sidebar,@"Focus controls",self,@selector(openFocus:),NSMakeRect(18,52,192,34),NO);
    ActionButton(sidebar,@"Quit Paperwash",self,@selector(quit:),NSMakeRect(18,14,192,30),NO);
    RuleLine(self.root,NSMakeRect(227,0,1,730));
    NSTextField *title=AddLabel(self.root,self.profile[@"name"],39,NSFontWeightRegular,Ink(),NSMakeRect(257,663,440,49));title.font=[NSFont fontWithName:@"Georgia" size:38]?:title.font;title.lineBreakMode=NSLineBreakByTruncatingTail;
    ActionButton(self.root,@"Edit workspace",self,@selector(editWorkspace:),NSMakeRect(704,672,124,33),NO);
    self.paperButton=ActionButton(self.root,@"Enable paper",self,@selector(togglePaper:),NSMakeRect(945,670,140,38),YES);
    self.pauseButton=ActionButton(self.root,@"True color",self,@selector(temporaryColor:),NSMakeRect(836,670,100,38),NO);
    self.displayStatus=AddLabel(self.root,@"",12,NSFontWeightMedium,Muted(),NSMakeRect(259,640,660,19));
    NSArray *tabs=@[@"Appearance",@"Focus",@"Screen Time",@"Automation",@"Insights"];
    for(NSInteger i=0;i<5;i++){
        PaperButton *item=ActionButton(self.root,tabs[i],self,@selector(selectTab:),NSMakeRect(257+i*106,593,101,34),NO);item.tag=i;item.state=self.tab==i;item.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    }
    self.sessionStatus=AddLabel(self.root,@"",12,NSFontWeightMedium,Muted(),NSMakeRect(790,601,295,23));self.sessionStatus.alignment=NSTextAlignmentRight;
    RuleLine(self.root,NSMakeRect(257,581,828,1));
    NSView *body=[[NSView alloc]initWithFrame:NSMakeRect(257,42,828,524)];[self.root addSubview:body];
    if(self.tab==TabDisplay)[self buildDisplay:body];else if(self.tab==TabFocus)[self buildFocus:body];else if(self.tab==TabScreenTime)[self buildScreenTime:body];else if(self.tab==TabAutomation)[self buildAutomation:body];else [self buildInsights:body];
    AddLabel(self.root,@"⌃ ⌥ P  Paper     ·     ⌃ ⌥ C  True color     ·     ⌃ ⌥ L  App lock",11,NSFontWeightRegular,Muted(),NSMakeRect(258,10,620,20));
    [self updateLiveUI];
}
- (void)openFocus:(id)sender {self.tab=TabFocus;[self buildStudio];[self showStudio:nil];}
- (void)selectTab:(NSButton *)button {self.tab=button.tag;[self buildStudio];}
- (void)buildDisplay:(NSView *)body {
    NSView *left=Card(body,NSMakeRect(0,0,340,524));AddLabel(left,@"Paper finish",21,NSFontWeightSemibold,Ink(),NSMakeRect(20,479,300,29));
    NSArray *finishes=@[@"Cotton",@"Graphite",@"Ivory"];NSMutableArray *buttons=[NSMutableArray array];
    for(NSInteger i=0;i<3;i++){PaperButton *button=ActionButton(left,finishes[i],self,@selector(presetChanged:),NSMakeRect(20+i*101,432,94,35),NO);button.tag=i;[buttons addObject:button];}self.presetButtons=buttons;
    RuleLine(left,NSMakeRect(20,416,300,1));
    self.sliders=[NSMutableArray array];self.values=[NSMutableArray array];NSArray *labels=@[@"Grayscale",@"Warmth",@"Matte softness",@"Paper grain",@"Dimming"];
    for(NSInteger i=0;i<5;i++){
        CGFloat y=360-i*65;AddLabel(left,labels[i],14,NSFontWeightMedium,Ink(),NSMakeRect(20,y+23,210,23));
        NSTextField *value=AddLabel(left,@"",12,NSFontWeightMedium,Muted(),NSMakeRect(242,y+23,77,23));value.alignment=NSTextAlignmentRight;
        NSSlider *slider=[[NSSlider alloc]initWithFrame:NSMakeRect(20,y,300,23)];slider.cell=[[MonoSliderCell alloc]init];slider.minValue=0;slider.maxValue=1;slider.continuous=YES;slider.target=self;slider.action=@selector(sliderChanged:);slider.tag=i;if(i==0){slider.numberOfTickMarks=2;slider.allowsTickMarkValuesOnly=YES;}[slider setAccessibilityLabel:labels[i]];[left addSubview:slider];[self.sliders addObject:slider];[self.values addObject:value];
    }
    ActionButton(left,@"Reset finish",self,@selector(resetAppearance:),NSMakeRect(20,18,300,34),NO);
    NSView *previewCard=Card(body,NSMakeRect(357,205,471,319));AddLabel(previewCard,@"Paper preview",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,273,420,27));
    self.preview=[[PreviewView alloc]initWithFrame:NSMakeRect(20,22,431,236)];[previewCard addSubview:self.preview];
    NSView *routing=Card(body,NSMakeRect(357,0,471,188));AddLabel(routing,@"Display routing",19,NSFontWeightSemibold,Ink(),NSMakeRect(20,144,430,28));
    NSMutableArray *names=[NSMutableArray arrayWithObject:@"All displays"];NSMutableArray *keys=[NSMutableArray arrayWithObject:@""];
    for(NSScreen *screen in NSScreen.screens){[names addObject:screen.localizedName?:@"Display"];[keys addObject:ScreenKey(screen)];}
    NSInteger selected=self.monitorKey?[keys indexOfObject:self.monitorKey]:0;if(selected==NSNotFound){selected=0;self.monitorKey=nil;}
    self.displayChoice=Choice(routing,names,selected,self,@selector(monitorChanged:),NSMakeRect(20,104,430,32));
    self.monitorToggle=Toggle(routing,self.monitorKey?@"Custom tones for this display":@"Shared appearance on every display",self.monitorKey&&self.profile[@"monitors"][self.monitorKey]!=nil,self,@selector(monitorOverrideChanged:),NSMakeRect(20,62,431,33));self.monitorToggle.enabled=self.monitorKey!=nil;
    Wrap(routing,@"Grayscale applies across macOS. Warmth, matte, grain and dimming can be customized for each monitor.",11,Muted(),NSMakeRect(20,15,429,39));
    [self updateAppearanceControls];
}
- (void)buildFocus:(NSView *)body {
    NSView *session=Card(body,NSMakeRect(0,270,398,254));AddLabel(session,@"Focus session",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,355,28));
    self.clockLabel=AddLabel(session,@"25:00",49,NSFontWeightMedium,Ink(),NSMakeRect(18,135,215,65));self.clockLabel.font=[NSFont monospacedDigitSystemFontOfSize:49 weight:NSFontWeightRegular];
    AddLabel(session,@"Work / min",11,NSFontWeightMedium,Muted(),NSMakeRect(235,178,78,18));AddLabel(session,@"Break / min",11,NSFontWeightMedium,Muted(),NSMakeRect(314,178,80,18));
    self.focusMinutesField=Input(session,[self.profile[@"focusMinutes"] stringValue],NSMakeRect(235,143,68,29));self.breakMinutesField=Input(session,[self.profile[@"breakMinutes"] stringValue],NSMakeRect(316,143,64,29));
    self.focusNote=AddLabel(session,@"Ready",11,NSFontWeightMedium,Muted(),NSMakeRect(20,116,360,18));
    self.strictButton=Toggle(session,@"Strict cooldown",[self.profile[@"strict"] boolValue],self,@selector(strictChanged:),NSMakeRect(20,75,175,31));
    self.cooldownField=Input(session,[self.profile[@"cooldown"] stringValue],NSMakeRect(205,76,58,28));for(NSTextField *field in @[self.focusMinutesField,self.breakMinutesField,self.cooldownField]){field.target=self;field.action=@selector(focusTimingChanged:);[(NSTextFieldCell *)field.cell setSendsActionOnEndEditing:YES];}AddLabel(session,@"seconds",11,NSFontWeightMedium,Muted(),NSMakeRect(274,81,96,18));
    self.focusButton=ActionButton(session,@"Start focus",self,@selector(toggleFocus:),NSMakeRect(20,17,358,41),YES);
    NSView *apps=Card(body,NSMakeRect(415,270,413,254));AddLabel(apps,@"Application rules",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,373,28));
    self.appModeChoice=Choice(apps,@[@"No app restrictions",@"Block selected apps",@"Allow only selected apps"],[self.profile[@"appMode"] integerValue],self,@selector(appModeChanged:),NSMakeRect(17,171,376,32));
    Wrap(apps,PWAppNames(self.profile[@"apps"]),12,Muted(),NSMakeRect(20,106,373,52));
    ActionButton(apps,@"Choose applications…",self,@selector(chooseRuleApps:),NSMakeRect(20,65,373,33),NO);
    Toggle(apps,@"Apply rules outside focus sessions",[self.profile[@"alwaysRules"] boolValue],self,@selector(alwaysRulesChanged:),NSMakeRect(20,17,373,34));
    NSView *web=Card(body,NSMakeRect(0,0,398,254));AddLabel(web,@"Website rules",19,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,358,27));
    self.webModeChoice=Choice(web,@[@"No website restrictions",@"Block listed domains",@"Allow only listed domains"],[self.profile[@"webMode"] integerValue],self,@selector(webModeChanged:),NSMakeRect(17,174,364,31));
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(20,91,358,77)];scroll.borderType=NSBezelBorder;scroll.hasVerticalScroller=YES;self.domainsField=[[NSTextView alloc]initWithFrame:scroll.contentView.bounds];self.domainsField.font=[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];self.domainsField.string=[self.profile[@"domains"] componentsJoinedByString:@"\n"];scroll.documentView=self.domainsField;[web addSubview:scroll];
    Wrap(web,@"One domain per line. Local HTML stays available.",11,Muted(),NSMakeRect(20,60,358,27));
    ActionButton(web,@"Save domains",self,@selector(saveDomains:),NSMakeRect(20,17,150,33),NO);
    ActionButton(web,@"Connect Chrome…",self,@selector(connectChrome:),NSMakeRect(178,17,200,33),NO);
    self.browserStatus=AddLabel(web,@"",10,NSFontWeightMedium,Muted(),NSMakeRect(220,213,158,18));self.browserStatus.alignment=NSTextAlignmentRight;
    NSView *lock=Card(body,NSMakeRect(415,0,413,254));AddLabel(lock,@"App lock",19,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,365,27));self.lockLabel=AddLabel(lock,@"",13,NSFontWeightMedium,Muted(),NSMakeRect(20,181,373,22));
    self.appLockChoose=ActionButton(lock,@"Choose app…",self,@selector(chooseLockApp:),NSMakeRect(20,138,181,35),NO);self.appLockButton=ActionButton(lock,@"Lock to app",self,@selector(toggleAppLock:),NSMakeRect(209,138,184,35),YES);
    RuleLine(lock,NSMakeRect(20,120,373,1));AddLabel(lock,@"Daily app limits",18,NSFontWeightSemibold,Ink(),NSMakeRect(20,83,365,25));
    self.limitText=Wrap(lock,[self limitSummary],12,Muted(),NSMakeRect(20,47,373,34));ActionButton(lock,@"Manage limits…",self,@selector(manageLimits:),NSMakeRect(20,11,373,31),NO);
}
- (void)openScreenTime:(id)sender {self.tab=TabScreenTime;[self buildStudio];[self showStudio:nil];}
- (void)buildScreenTime:(NSView *)body {
    NSView *limits=Card(body,NSMakeRect(0,0,506,524));AddLabel(limits,@"Screen Time",23,NSFontWeightSemibold,Ink(),NSMakeRect(20,477,330,31));
    self.screenTimeOverview=AddLabel(limits,@"Persistent app limits and scheduled restrictions",11,NSFontWeightMedium,Muted(),NSMakeRect(20,452,462,18));
    ActionButton(limits,@"+  Add app",self,@selector(addScreenTimeLimit:),NSMakeRect(370,479,116,31),YES);
    RuleLine(limits,NSMakeRect(20,435,466,1));
    AddLabel(limits,@"APPLICATION",10,NSFontWeightSemibold,Muted(),NSMakeRect(20,410,190,15));AddLabel(limits,@"TODAY / LIMIT",10,NSFontWeightSemibold,Muted(),NSMakeRect(220,410,132,15));
    self.limitUsageLabels=[NSMutableDictionary dictionary];self.limitStatusLabels=[NSMutableDictionary dictionary];
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(16,65,474,336)];scroll.drawsBackground=NO;scroll.hasVerticalScroller=YES;scroll.autohidesScrollers=YES;
    CGFloat height=MAX(336,self.data.limits.count*82);NSView *list=[[NSView alloc]initWithFrame:NSMakeRect(0,0,466,height)];scroll.documentView=list;[limits addSubview:scroll];
    if(!self.data.limits.count){Wrap(list,@"Set a daily allowance for an app, block it during specified hours, or pause it temporarily. Once restricted, Paperwash displays an access shield until the allowed time.",13,Muted(),NSMakeRect(8,height-110,444,100));}
    for(NSUInteger i=0;i<self.data.limits.count;i++){
        NSDictionary *limit=self.data.limits[i];CGFloat y=height-81-i*82;NSString *identifier=limit[@"id"];
        NSTextField *name=AddLabel(list,limit[@"name"],14,NSFontWeightSemibold,Ink(),NSMakeRect(7,y+48,192,23));name.lineBreakMode=NSLineBreakByTruncatingTail;
        NSTextField *usage=AddLabel(list,@"",13,NSFontWeightMedium,Ink(),NSMakeRect(205,y+48,150,23));self.limitUsageLabels[identifier]=usage;
        NSTextField *status=AddLabel(list,@"",11,NSFontWeightMedium,Muted(),NSMakeRect(7,y+20,346,22));status.lineBreakMode=NSLineBreakByTruncatingTail;self.limitStatusLabels[identifier]=status;
        PaperButton *edit=ActionButton(list,@"Edit",self,@selector(editScreenTimeRow:),NSMakeRect(364,y+42,94,31),NO);edit.tag=i;
        PaperButton *pause=ActionButton(list,[limit[@"temporaryUntil"] doubleValue]>NSDate.date.timeIntervalSince1970?@"Resume…":@"Pause…",self,@selector(pauseScreenTimeRow:),NSMakeRect(364,y+5,94,30),NO);pause.tag=i;
        RuleLine(list,NSMakeRect(7,y,451,1));
    }
    [scroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,height-336))];[scroll reflectScrolledClipView:scroll.contentView];
    Wrap(limits,@"Daily counters reset at midnight. Blocked apps display a full-screen shield; you can return to other permitted apps.",11,Muted(),NSMakeRect(20,14,466,42));

    NSView *protection=Card(body,NSMakeRect(523,282,305,242));AddLabel(protection,@"Protection",20,NSFontWeightSemibold,Ink(),NSMakeRect(18,196,270,28));
    self.guardStatus=AddLabel(protection,@"Standard shield active",12,NSFontWeightMedium,Muted(),NSMakeRect(18,162,266,24));
    Wrap(protection,@"Enhanced enforcement uses macOS Accessibility to suppress input to restricted apps before the shield appears.",12,Muted(),NSMakeRect(18,90,269,61));
    self.guardButton=ActionButton(protection,@"Enable enhanced protection…",self,@selector(configureEnhancedProtection:),NSMakeRect(18,50,269,33),NO);
    Toggle(protection,@"Authenticate limit changes",self.protectLimits,self,@selector(protectionChanged:),NSMakeRect(18,11,269,32));

    NSView *guided=Card(body,NSMakeRect(523,0,305,265));AddLabel(guided,@"Guided App Lock",20,NSFontWeightSemibold,Ink(),NSMakeRect(18,220,266,28));
    Wrap(guided,@"Choose one app in Focus. Other applications show a shield when accessed.",12,Muted(),NSMakeRect(18,170,269,44));
    AddLabel(guided,@"Lock duration / min",12,NSFontWeightMedium,Ink(),NSMakeRect(18,137,163,20));self.guidedDurationField=Input(guided,[@(self.guidedMinutes) stringValue],NSMakeRect(195,130,92,30));
    ActionButton(guided,@"Save duration",self,@selector(saveGuidedDuration:),NSMakeRect(18,90,269,31),NO);
    ActionButton(guided,@"Try a 5-second shield",self,@selector(previewRestrictionShield:),NSMakeRect(18,49,269,32),YES);
    ActionButton(guided,@"Open macOS Screen Time",self,@selector(openSystemScreenTime:),NSMakeRect(18,10,269,31),NO);
    [self updateScreenTimeRows];
}

- (void)buildAutomation:(NSView *)body {
    NSView *schedule=Card(body,NSMakeRect(0,268,404,256));AddLabel(schedule,@"Daily schedule",21,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,364,29));Wrap(schedule,@"Automatically switch to this workspace at the selected time, every day.",12,Muted(),NSMakeRect(20,165,364,35));
    AddLabel(schedule,@"START",10,NSFontWeightSemibold,Muted(),NSMakeRect(20,135,160,15));AddLabel(schedule,@"END",10,NSFontWeightSemibold,Muted(),NSMakeRect(210,135,160,15));
    self.scheduleStartField=Input(schedule,self.profile[@"scheduleStart"],NSMakeRect(20,100,173,31));self.scheduleEndField=Input(schedule,self.profile[@"scheduleEnd"],NSMakeRect(210,100,173,31));
    Toggle(schedule,@"Daily schedule",[self.profile[@"scheduleEnabled"] boolValue],self,@selector(scheduleEnabledChanged:),NSMakeRect(20,56,364,33));ActionButton(schedule,@"Save schedule",self,@selector(saveSchedule:),NSMakeRect(20,17,364,30),YES);
    NSView *trigger=Card(body,NSMakeRect(421,268,407,256));AddLabel(trigger,@"Per-app workspaces",21,NSFontWeightSemibold,Ink(),NSMakeRect(20,210,367,28));Wrap(trigger,@"Switch to this workspace when you bring one of these apps to the front. Each app can belong to one automatic workspace.",12,Muted(),NSMakeRect(20,153,367,50));
    Wrap(trigger,PWAppNames(self.profile[@"autoApps"]),12,Ink(),NSMakeRect(20,72,367,65));ActionButton(trigger,@"Assign applications…",self,@selector(chooseAutoApps:),NSMakeRect(20,21,367,37),NO);
    NSView *adaptive=Card(body,NSMakeRect(0,0,404,251));AddLabel(adaptive,@"Adaptive appearance",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,202,365,28));Wrap(adaptive,@"Gently increase warmth and dimming in the evening using local time. The adjustments fade out in the morning.",12,Muted(),NSMakeRect(20,149,364,43));
    Toggle(adaptive,@"Adaptive paper mode",[self.profile[@"adaptive"] boolValue],self,@selector(adaptiveChanged:),NSMakeRect(20,98,364,36));
    AddLabel(adaptive,@"06:00",11,NSFontWeightMedium,Muted(),NSMakeRect(20,60,90,19));AddLabel(adaptive,@"18:00",11,NSFontWeightMedium,Muted(),NSMakeRect(293,60,90,19));NSView *band=[[NSView alloc]initWithFrame:NSMakeRect(20,48,364,6)];band.wantsLayer=YES;CAGradientLayer *gradient=[CAGradientLayer layer];gradient.frame=band.bounds;gradient.colors=@[(id)Gray(.88).CGColor,(id)Gray(.35).CGColor];gradient.startPoint=CGPointMake(0,.5);gradient.endPoint=CGPointMake(1,.5);[band.layer addSublayer:gradient];[adaptive addSubview:band];AddLabel(adaptive,@"Daylight",11,NSFontWeightRegular,Muted(),NSMakeRect(20,15,170,18));AddLabel(adaptive,@"Evening",11,NSFontWeightRegular,Muted(),NSMakeRect(293,15,90,18));
    NSView *system=Card(body,NSMakeRect(421,0,407,251));AddLabel(system,@"Continuity",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,202,367,28));
    Toggle(system,@"Resume workspace at launch",self.resumeOnLaunch,self,@selector(resumeChanged:),NSMakeRect(20,152,367,36));Toggle(system,@"Keep native tones when Mac locks",self.keepLocked,self,@selector(keepLockedChanged:),NSMakeRect(20,105,367,36));Wrap(system,@"Workspaces stay selected between launches. The secure Mac lock screen may limit the display effect; grain returns after unlocking.",12,Muted(),NSMakeRect(20,20,367,72));
}
- (void)buildInsights:(NSView *)body {
    NSArray *titles=@[@"FOCUS TODAY",@"COMPLETED SESSIONS",@"DISTRACTIONS"];
    for(NSInteger i=0;i<3;i++){
        NSView *card=Card(body,NSMakeRect(i*279,396,270,128));AddLabel(card,titles[i],10,NSFontWeightSemibold,Muted(),NSMakeRect(20,96,230,18));NSTextField *stat=AddLabel(card,@"—",36,NSFontWeightMedium,Ink(),NSMakeRect(20,34,230,51));stat.font=[NSFont monospacedDigitSystemFontOfSize:36 weight:NSFontWeightRegular];if(i==0)self.insightFocus=stat;else if(i==1)self.insightSessions=stat;else self.insightDistractions=stat;
        AddLabel(card,i==0?@"Active time in focus":i==1?@"Work intervals completed":@"Blocked app attempts",11,NSFontWeightRegular,Muted(),NSMakeRect(20,12,230,17));
    }
    NSView *week=Card(body,NSMakeRect(0,142,404,238));AddLabel(week,@"Last seven days",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,193,364,28));self.insightWeekly=AddLabel(week,@"",12,NSFontWeightMedium,Muted(),NSMakeRect(20,165,364,20));
    self.weekChart=[[WeekChart alloc]initWithFrame:NSMakeRect(20,17,364,137)];[week addSubview:self.weekChart];
    NSView *usage=Card(body,NSMakeRect(421,142,407,238));AddLabel(usage,@"Today's app activity",20,NSFontWeightSemibold,Ink(),NSMakeRect(20,193,367,28));self.usageList=[[NSView alloc]initWithFrame:NSMakeRect(20,15,367,165)];[usage addSubview:self.usageList];
    NSView *goals=Card(body,NSMakeRect(0,0,828,126));AddLabel(goals,@"Study goals",18,NSFontWeightSemibold,Ink(),NSMakeRect(20,88,780,25));AddLabel(goals,@"Daily minutes",12,NSFontWeightMedium,Muted(),NSMakeRect(20,60,110,18));self.goalDayField=Input(goals,[@(self.data.dailyGoal) stringValue],NSMakeRect(20,23,110,30));AddLabel(goals,@"Weekly minutes",12,NSFontWeightMedium,Muted(),NSMakeRect(145,60,110,18));self.goalWeekField=Input(goals,[@(self.data.weeklyGoal) stringValue],NSMakeRect(145,23,110,30));
    ActionButton(goals,@"Save goals",self,@selector(saveGoals:),NSMakeRect(270,23,115,30),YES);Toggle(goals,@"Track local activity",self.data.tracking,self,@selector(trackingChanged:),NSMakeRect(414,23,198,31));ActionButton(goals,@"Clear history…",self,@selector(clearActivity:),NSMakeRect(625,23,183,31),NO);AddLabel(goals,@"Activity stays on this Mac",12,NSFontWeightRegular,Muted(),NSMakeRect(414,60,390,18));
    [self updateInsights];
}
- (void)saveProfile {if(!self.testingRestrictions)[self.data save];}
- (void)selectWorkspace:(id)sender {
    NSString *identifier=[sender isKindOfClass:NSMenuItem.class]?[sender representedObject]:self.data.workspaces[[sender tag]][@"id"];
    [self switchWorkspace:identifier manual:YES];
}
- (void)switchWorkspace:(NSString *)identifier manual:(BOOL)manual {
    if(![self.data workspaceWithID:identifier])return;
    BOOL changed=![identifier isEqualToString:self.data.selectedID];
    if(changed&&self.appLockActive&&manual){[self showNotice:@"App Lock is active" detail:@"Unlock the current app before changing workspaces."];return;}
    if(changed&&self.focusPhase){if(!manual||![self canEndFocus]){[self updateLiveUI];return;}[self finishFocus];}
    self.data.selectedID=identifier;self.monitorKey=nil;self.workspaceEngaged=YES;self.paperRequested=[self.profile[@"paperEnabled"] boolValue];self.pauseUntil=nil;
    [self saveProfile];[self applyAppearance];[self publishWebsitePolicy];[self buildStudio];
}
- (void)addWorkspace:(id)sender {
    NSAlert *alert=[NSAlert new];alert.messageText=@"New workspace";alert.informativeText=@"Give this set of display, focus and automation settings a name.";NSTextField *field=[[NSTextField alloc]initWithFrame:NSMakeRect(0,0,250,28)];field.placeholderString=@"e.g. Research";alert.accessoryView=field;[alert addButtonWithTitle:@"Create"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response!=NSAlertFirstButtonReturn)return;NSString *name=[field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!name.length)return;NSMutableDictionary *profile=PWWorkspace(name,@"square.grid.2x2",0,YES);profile[@"appearance"]=self.profile[@"appearance"];[self.data.workspaces addObject:profile];[self saveProfile];[self switchWorkspace:profile[@"id"] manual:YES];}];
}
- (void)editWorkspace:(id)sender {
    NSMutableDictionary *profile=self.profile;NSAlert *alert=[NSAlert new];alert.messageText=@"Edit workspace";NSTextField *field=[[NSTextField alloc]initWithFrame:NSMakeRect(0,0,240,28)];field.stringValue=profile[@"name"];alert.accessoryView=field;[alert addButtonWithTitle:@"Save name"];[alert addButtonWithTitle:@"Duplicate"];[alert addButtonWithTitle:@"Delete…"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){
        if(response==NSAlertFirstButtonReturn){NSString *name=[field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(name.length){profile[@"name"]=name;[self saveProfile];[self buildStudio];}}
        else if(response==NSAlertSecondButtonReturn){NSMutableDictionary *copy=[profile mutableCopy];copy[@"id"]=NSUUID.UUID.UUIDString;copy[@"name"]=[profile[@"name"] stringByAppendingString:@" copy"];copy[@"autoApps"]=@[];copy[@"scheduleEnabled"]=@NO;[self.data.workspaces addObject:copy];[self saveProfile];[self switchWorkspace:copy[@"id"] manual:YES];}
        else if(response==NSAlertThirdButtonReturn&&self.data.workspaces.count>1&&self.focusPhase==0){NSAlert *confirm=[NSAlert new];confirm.messageText=[NSString stringWithFormat:@"Delete %@?",profile[@"name"]];[confirm addButtonWithTitle:@"Delete"];[confirm addButtonWithTitle:@"Cancel"];[confirm beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r){if(r==NSAlertFirstButtonReturn){[self.data.workspaces removeObject:profile];[self switchWorkspace:self.data.workspaces.firstObject[@"id"] manual:YES];}}];}
    }];
}
- (PaperSettings *)editSettings {
    PaperSettings *base=[PaperSettings new];[base loadDictionary:self.profile[@"appearance"]];return SettingsForDisplay(base,self.profile[@"monitors"],self.monitorKey?:@"");
}
- (BOOL)editingCustomMonitor{return self.monitorKey && self.profile[@"monitors"][self.monitorKey]!=nil;}
- (void)storeAppearance:(PaperSettings *)settings {
    if([self editingCustomMonitor]){NSMutableDictionary *overrides=[self.profile[@"monitors"] mutableCopy];NSMutableDictionary *values=[[settings dictionary] mutableCopy];[values removeObjectForKey:@"desaturate"];overrides[self.monitorKey]=values;self.profile[@"monitors"]=overrides;}
    else self.profile[@"appearance"]=[settings dictionary];
    [self saveProfile];[self applyAppearance];[self updateAppearanceControls];[self updateLiveUI];
}
- (void)updateAppearanceControls {
    if(!self.sliders.count)return;PaperSettings *edit=[self editSettings];NSArray *numbers=@[@(edit.desaturate),@(edit.warmth),@(edit.matte),@(edit.grain),@(edit.dim)];BOOL custom=[self editingCustomMonitor];
    for(NSInteger i=0;i<5;i++){self.sliders[i].doubleValue=[numbers[i] doubleValue];self.sliders[i].enabled=i==0?(self.monitorKey==nil&&self.paper.saturationAvailable):(!self.monitorKey||custom);self.values[i].stringValue=i==0?(edit.desaturate?@"On":@"Off"): [NSString stringWithFormat:@"%.0f%%",100*[numbers[i] doubleValue]];}
    for(NSInteger i=0;i<(NSInteger)self.presetButtons.count;i++){self.presetButtons[i].state=edit.preset==i;self.presetButtons[i].enabled=!self.monitorKey||custom;[self.presetButtons[i] setNeedsDisplay:YES];}
    self.preview.settings=edit;self.preview.enabled=!self.paper.enabled;[self.preview setNeedsDisplay:YES];
}
- (void)presetChanged:(NSButton *)sender {PaperSettings *edit=[self editSettings];CGFloat gray=edit.desaturate;[edit applyPreset:sender.tag];if(self.monitorKey)edit.desaturate=gray;[self storeAppearance:edit];}
- (void)resetAppearance:(id)sender {PaperSettings *edit=[self editSettings];CGFloat gray=edit.desaturate;[edit applyPreset:0];if(self.monitorKey)edit.desaturate=gray;[self storeAppearance:edit];}
- (void)sliderChanged:(NSSlider *)slider {
    PaperSettings *edit=[self editSettings];CGFloat value=slider.doubleValue;switch(slider.tag){case 0:edit.desaturate=value>=.5?1:0;break;case 1:edit.warmth=value;break;case 2:edit.matte=value;break;case 3:edit.grain=value;break;case 4:edit.dim=value;break;}edit.preset=-1;[self storeAppearance:edit];
}
- (void)monitorChanged:(NSPopUpButton *)sender {NSInteger index=sender.indexOfSelectedItem;self.monitorKey=index>0&&index<=(NSInteger)NSScreen.screens.count?ScreenKey(NSScreen.screens[index-1]):nil;[self buildStudio];}
- (void)monitorOverrideChanged:(NSButton *)sender {
    if(!self.monitorKey)return;NSMutableDictionary *overrides=[self.profile[@"monitors"] mutableCopy]?:[NSMutableDictionary dictionary];
    if(sender.state){NSMutableDictionary *appearance=[self.profile[@"appearance"] mutableCopy];[appearance removeObjectForKey:@"desaturate"];overrides[self.monitorKey]=appearance;}else [overrides removeObjectForKey:self.monitorKey];self.profile[@"monitors"]=overrides;[self saveProfile];[self applyAppearance];[self buildStudio];
}
- (void)displayChanged:(NSNotification *)note {if(self.shield.visible&&!self.authenticating)[self.shield rebuild];if(self.tab==TabDisplay)[self buildStudio];}
- (CGFloat)adaptiveFactor {
    if(![self.profile[@"adaptive"] boolValue])return 0;
    NSDateComponents *c=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];CGFloat hour=c.hour+c.minute/60.;
    if(hour>=18)return Clamp((hour-18)/4);if(hour<6)return 1;if(hour<8)return (8-hour)/2;return 0;
}
- (void)applyAppearance {
    [self.settings loadDictionary:self.profile[@"appearance"]];CGFloat adaptive=[self adaptiveFactor];self.settings.warmth=Clamp(self.settings.warmth+.32*adaptive);self.settings.dim=Clamp(self.settings.dim+.16*adaptive);
    NSMutableDictionary *overrides=[NSMutableDictionary dictionary];for(NSString *key in self.profile[@"monitors"]){NSMutableDictionary *values=[self.profile[@"monitors"][key] mutableCopy];values[@"warmth"]=@(Clamp([values[@"warmth"] doubleValue]+.32*adaptive));values[@"dim"]=@(Clamp([values[@"dim"] doubleValue]+.16*adaptive));overrides[key]=values;}
    self.paper.overrides=overrides;BOOL on=self.paperRequested&&(!self.pauseUntil||self.pauseUntil.timeIntervalSinceNow<=0)&&(!self.screenLocked||self.keepLocked);
    BOOL was=self.paper.enabled;[self.paper setActive:on];if(was&&on)[self.paper refresh];
}
- (void)togglePaper:(id)sender {self.paperRequested=!self.paperRequested;self.pauseUntil=nil;self.workspaceEngaged=YES;self.profile[@"paperEnabled"]=@(self.paperRequested);[self saveProfile];[self applyAppearance];[self updateAppearanceControls];[self updateLiveUI];}
- (void)temporaryColor:(id)sender {if(!self.paperRequested)return;self.pauseUntil=self.pauseUntil?nil:[NSDate dateWithTimeIntervalSinceNow:30];[self applyAppearance];[self updateAppearanceControls];[self updateLiveUI];}
- (void)focusTimingChanged:(id)sender {if(self.focusPhase||!self.focusMinutesField)return;NSInteger focus=self.focusMinutesField.integerValue,rest=self.breakMinutesField.integerValue,cooldown=self.cooldownField.integerValue;if(focus>=1&&focus<=240&&rest>=0&&rest<=60&&cooldown>=5&&cooldown<=300){self.profile[@"focusMinutes"]=@(focus);self.profile[@"breakMinutes"]=@(rest);self.profile[@"cooldown"]=@(cooldown);[self saveProfile];[self updateLiveUI];}}
- (void)strictChanged:(NSButton *)sender {if(self.focusPhase){sender.state=[self.profile[@"strict"] boolValue];[sender setNeedsDisplay:YES];return;}self.profile[@"strict"]=@(sender.state==NSControlStateValueOn);[self saveProfile];}
- (void)toggleFocus:(id)sender {
    if(self.focusPhase){if([self canEndFocus])[self finishFocus];[self updateLiveUI];return;}
    NSInteger focus=self.focusMinutesField&&self.tab==TabFocus?self.focusMinutesField.integerValue:[self.profile[@"focusMinutes"] integerValue];NSInteger rest=self.breakMinutesField&&self.tab==TabFocus?self.breakMinutesField.integerValue:[self.profile[@"breakMinutes"] integerValue];NSInteger cooldown=self.cooldownField&&self.tab==TabFocus?self.cooldownField.integerValue:[self.profile[@"cooldown"] integerValue];
    if(focus<1||focus>240||rest<0||rest>60||cooldown<5||cooldown>300){[self showNotice:@"Check session settings" detail:@"Use 1–240 work minutes, 0–60 break minutes and a 5–300 second cooldown."];return;}
    if(self.tab==TabFocus)[self commitDomains:NO];
    self.profile[@"focusMinutes"]=@(focus);self.profile[@"breakMinutes"]=@(rest);self.profile[@"cooldown"]=@(cooldown);[self saveProfile];
    self.paperWasOn=self.paperRequested;self.workspaceEngaged=YES;self.paperRequested=[self.profile[@"paperEnabled"] boolValue]||self.paperRequested;self.focusPhase=1;self.focusEnd=[NSDate dateWithTimeIntervalSinceNow:focus*60];self.cooldownUntil=nil;
    [self applyAppearance];[self publishWebsitePolicy];[self updateAppearanceControls];[self updateLiveUI];
}
- (BOOL)canEndFocus {
    if(self.focusPhase!=1||![self.profile[@"strict"] boolValue])return YES;
    if(!self.cooldownUntil){self.cooldownUntil=[NSDate dateWithTimeIntervalSinceNow:[self.profile[@"cooldown"] integerValue]];self.focusNote.stringValue=@"Cooldown started. You can end after it finishes.";return NO;}
    return self.cooldownUntil.timeIntervalSinceNow<=0;
}
- (void)finishFocus {self.focusPhase=0;self.focusEnd=nil;self.cooldownUntil=nil;self.paperRequested=self.paperWasOn;[self applyAppearance];[self publishWebsitePolicy];[self saveProfile];[self updateAppearanceControls];[self updateLiveUI];}
- (void)advanceFocus {
    if(!self.focusPhase||self.focusEnd.timeIntervalSinceNow>0)return;
    if(self.focusPhase==1){[self.data recordCompletedSession];NSInteger minutes=[self.profile[@"breakMinutes"] integerValue];if(minutes>0){self.focusPhase=2;self.focusEnd=[NSDate dateWithTimeIntervalSinceNow:minutes*60];self.cooldownUntil=nil;[self publishWebsitePolicy];[self saveProfile];return;}}
    [self finishFocus];
}
- (BOOL)workspaceRulesActive{return self.focusPhase==1 || (self.workspaceEngaged&&[self.profile[@"alwaysRules"] boolValue]);}
- (void)appModeChanged:(NSPopUpButton *)sender {if(self.focusPhase==1&&[self.profile[@"strict"] boolValue])return;self.profile[@"appMode"]=@(sender.indexOfSelectedItem);[self saveProfile];}
- (void)alwaysRulesChanged:(NSButton *)sender {if(self.focusPhase==1&&[self.profile[@"strict"] boolValue]){sender.state=[self.profile[@"alwaysRules"] boolValue];[sender setNeedsDisplay:YES];return;}self.profile[@"alwaysRules"]=@(sender.state==NSControlStateValueOn);self.workspaceEngaged=YES;[self saveProfile];[self publishWebsitePolicy];[self updateLiveUI];}
- (void)webModeChanged:(NSPopUpButton *)sender {if(self.focusPhase==1&&[self.profile[@"strict"] boolValue])return;self.profile[@"webMode"]=@(sender.indexOfSelectedItem);[self commitDomains:NO];[self saveProfile];[self publishWebsitePolicy];}
- (void)commitDomains:(BOOL)showNote {if(!self.domainsField)return;NSArray *domains=PWNormalizeDomains(self.domainsField.string);self.profile[@"domains"]=domains;self.domainsField.string=[domains componentsJoinedByString:@"\n"];[self saveProfile];[self publishWebsitePolicy];if(showNote && !domains.count && [self.profile[@"webMode"] integerValue]>0)[self showNotice:@"Add website domains" detail:@"No valid domains are listed, so website rules will stay inactive."];}
- (void)saveDomains:(id)sender {if(self.focusPhase==1&&[self.profile[@"strict"] boolValue])return;[self commitDomains:YES];[self updateLiveUI];}
- (void)publishWebsitePolicy {if(self.testingRestrictions)return;NSDictionary *p=self.profile;PWWriteBrowserPolicy(p[@"name"],[p[@"webMode"] integerValue],p[@"domains"],[self workspaceRulesActive]);}
- (void)connectChrome:(id)sender {
    NSError *error=nil;if(!PWRegisterBrowserHost(&error)){[self showNotice:@"Chrome connection unavailable" detail:error.localizedDescription?:@"The browser companion is missing from this app bundle."];return;}
    NSString *extension=[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"BrowserExtension"];
    NSAlert *alert=[NSAlert new];alert.messageText=@"Connect Paperwash to Chrome";alert.informativeText=@"In Chrome, open Extensions, enable Developer mode, choose Load unpacked, and select the BrowserExtension folder. Paperwash will then send only the active workspace's domain rules to Chrome.";
    [alert addButtonWithTitle:@"Open Chrome extensions"];[alert addButtonWithTitle:@"Reveal extension folder"];[alert addButtonWithTitle:@"Done"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn){NSURL *chrome=[[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier:@"com.google.Chrome"];if(chrome){NSWorkspaceOpenConfiguration *config=[NSWorkspaceOpenConfiguration configuration];config.activates=YES;[NSWorkspace.sharedWorkspace openURLs:@[[NSURL URLWithString:@"chrome://extensions/"]] withApplicationAtURL:chrome configuration:config completionHandler:nil];}[[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:extension]]];}else if(response==NSAlertSecondButtonReturn)[[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:extension]]];}];
}
- (void)showNotice:(NSString *)title detail:(NSString *)detail {[self showStudio:nil];NSAlert *alert=[NSAlert new];alert.messageText=title;alert.informativeText=detail;[alert addButtonWithTitle:@"OK"];[alert beginSheetModalForWindow:self.window completionHandler:nil];}
- (void)pickApplications:(BOOL)multiple title:(NSString *)title completion:(void (^)(NSArray *apps))completion {
    [self showStudio:nil];NSOpenPanel *panel=[NSOpenPanel openPanel];panel.title=title;panel.prompt=@"Choose";panel.canChooseFiles=YES;panel.canChooseDirectories=NO;panel.allowsMultipleSelection=multiple;panel.allowedFileTypes=@[@"app"];panel.directoryURL=[NSURL fileURLWithPath:@"/Applications" isDirectory:YES];
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response!=NSModalResponseOK)return;NSMutableArray *records=[NSMutableArray array];for(NSURL *url in panel.URLs){NSDictionary *record=PWAppRecord(url);if(record&&!PWAppListed(records,record[@"id"]))[records addObject:record];}completion(records);}];
}
- (void)chooseAppsForKey:(NSString *)key title:(NSString *)title {
    NSMutableDictionary *profile=self.profile;NSArray *current=profile[key];
    void (^apply)(NSArray *,BOOL)=^(NSArray *chosen,BOOL append){NSMutableArray *apps=append?[current mutableCopy]:[NSMutableArray array];for(NSDictionary *app in chosen)if(!PWAppListed(apps,app[@"id"]))[apps addObject:app];
        if([key isEqualToString:@"autoApps"]){for(NSMutableDictionary *other in self.data.workspaces){if(other==profile)continue;NSMutableArray *remaining=[NSMutableArray array];for(NSDictionary *app in other[@"autoApps"])if(!PWAppListed(apps,app[@"id"]))[remaining addObject:app];other[@"autoApps"]=remaining;}}
        profile[key]=apps;[self saveProfile];[self buildStudio];};
    if(!current.count){[self pickApplications:YES title:title completion:^(NSArray *apps){apply(apps,NO);}];return;}
    NSAlert *alert=[NSAlert new];alert.messageText=title;alert.informativeText=PWAppNames(current);[alert addButtonWithTitle:@"Add apps…"];[alert addButtonWithTitle:@"Replace list…"];[alert addButtonWithTitle:@"Clear list"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response==NSAlertThirdButtonReturn){apply(@[],NO);return;}if(response==NSAlertFirstButtonReturn||response==NSAlertSecondButtonReturn)[self pickApplications:YES title:title completion:^(NSArray *apps){apply(apps,response==NSAlertFirstButtonReturn);}];}];
}
- (void)chooseRuleApps:(id)sender {if(self.focusPhase==1&&[self.profile[@"strict"] boolValue]){[self showNotice:@"Strict focus is active" detail:@"End the focus session before changing its app rules."];return;}[self chooseAppsForKey:@"apps" title:@"Workspace application rules"];}
- (void)chooseAutoApps:(id)sender {[self chooseAppsForKey:@"autoApps" title:@"Automatic workspace applications"];}
- (void)chooseLockApp:(id)sender {if(self.appLockActive)return;[self pickApplications:NO title:@"Choose the only app allowed in App Lock" completion:^(NSArray *apps){if(apps.count){self.lockedApp=apps.firstObject;[NSUserDefaults.standardUserDefaults setObject:self.lockedApp forKey:@"lockedApp"];[self updateLiveUI];}}];}
- (void)toggleAppLock:(id)sender {
    if(self.shield.visible){[self emergencyAccess];return;}
    if(self.appLockActive){[self authorize:@"End Guided App Lock" completion:^(BOOL allowed){if(allowed)[self endAppLock];}];return;}
    if(!self.lockedApp){[self openFocus:nil];[self chooseLockApp:nil];return;}
    if([self.data restrictionForApp:self.lockedApp[@"id"] date:NSDate.date]){[self showNotice:@"This app has a Screen Time restriction" detail:@"App Lock respects your daily and scheduled limits. Choose an available app."];return;}
    NSURL *url=[NSURL fileURLWithPath:self.lockedApp[@"path"]];if(![[NSFileManager defaultManager] fileExistsAtPath:url.path]){[self showNotice:@"Choose the app again" detail:@"The selected application has moved or is missing."];return;}
    self.appLockActive=YES;self.appLockReady=NO;self.appLockEnd=[NSDate dateWithTimeIntervalSinceNow:self.guidedMinutes*60];[self updateLiveUI];
    [self openGuidedApp];
}
- (void)openGuidedApp {
    if(!self.lockedApp)return;NSURL *url=[NSURL fileURLWithPath:self.lockedApp[@"path"]];NSWorkspaceOpenConfiguration *configuration=[NSWorkspaceOpenConfiguration configuration];configuration.activates=YES;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:url configuration:configuration completionHandler:^(NSRunningApplication *application,NSError *error){dispatch_async(dispatch_get_main_queue(),^{if(!self.appLockActive)return;if(error){[self endAppLock];[self showNotice:@"Could not open the app" detail:error.localizedDescription];}else self.appLockReady=YES;});}];
}
- (void)endAppLock {self.appLockActive=NO;self.appLockReady=NO;self.appLockEnd=nil;[self refreshShield];[self updateLiveUI];}
- (NSDictionary *)restrictionForIdentifier:(NSString *)identifier {
    if(!identifier||[identifier isEqualToString:PaperwashBundleID])return nil;
    NSDate *override=self.emergencyOverrides[identifier];if(override&&override.timeIntervalSinceNow>0)return nil;
    NSDictionary *limit=[self.data restrictionForApp:identifier date:NSDate.date];if(limit)return limit;
    if(self.appLockActive&&(!self.appLockEnd||self.appLockEnd.timeIntervalSinceNow>0)&&![identifier isEqualToString:self.lockedApp[@"id"]])return self.appLockEnd?@{@"reason":@"Guided App Lock",@"until":self.appLockEnd}:@{@"reason":@"Guided App Lock"};
    if([self workspaceRulesActive]&&PWAppBlocked([self.profile[@"appMode"] integerValue],self.profile[@"apps"],identifier)){
        if(self.focusPhase==1&&self.focusEnd&&!([self.profile[@"alwaysRules"] boolValue]))return @{@"reason":@"Focus restriction",@"until":self.focusEnd};
        return @{@"reason":@"Workspace restriction"};
    }
    return nil;
}
- (BOOL)shouldBlock:(NSString *)identifier {return [self restrictionForIdentifier:identifier]!=nil;}
- (NSString *)shieldReturnTitle {
    if(self.appLockActive&&![self shouldBlock:self.lockedApp[@"id"]])return [NSString stringWithFormat:@"Return to %@",self.lockedApp[@"name"]];
    if(self.lastAllowedApp&&!self.lastAllowedApp.terminated&&![self shouldBlock:self.lastAllowedApp.bundleIdentifier])return [NSString stringWithFormat:@"Return to %@",self.lastAllowedApp.localizedName?:@"allowed app"];
    return @"Return to Paperwash";
}
- (void)enforceAppRules:(NSRunningApplication *)application {
    if(self.screenLocked||self.authenticating||self.previewShield||!application||application.activationPolicy!=NSApplicationActivationPolicyRegular||[application.bundleIdentifier isEqualToString:PaperwashBundleID])return;
    NSString *identifier=application.bundleIdentifier;if(!identifier)return;
    NSDictionary *restriction=[self restrictionForIdentifier:identifier];
    if(!restriction){self.lastAllowedApp=application;if(self.shield.visible)[self dismissRestrictionShield];return;}
    if(![self.lastBlockedID isEqualToString:identifier]||!self.lastBlockedDate||-self.lastBlockedDate.timeIntervalSinceNow>4){[self.data recordInterruption];self.lastBlockedID=identifier;self.lastBlockedDate=NSDate.date;[self saveProfile];}
    self.blockedIdentifier=identifier;self.blockedApplication=application;
    [self.shield showApp:application.localizedName?:identifier reason:restriction[@"reason"] until:restriction[@"until"] returnTitle:[self shieldReturnTitle]];
    // The shield takes keyboard focus and intercepts pointer input; the restricted app is also hidden.
    [application hide];
}
- (void)applicationActivated:(NSNotification *)note {
    NSRunningApplication *app=note.userInfo[NSWorkspaceApplicationKey];if(!app)return;
    if(![note.name isEqualToString:NSWorkspaceDidActivateApplicationNotification]){if(NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=app.processIdentifier)return;}
    if(!self.screenLocked&&!self.focusPhase&&!self.appLockActive&&!self.shield.visible&&![self shouldBlock:app.bundleIdentifier]){
        for(NSDictionary *profile in self.data.workspaces)if(PWAppListed(profile[@"autoApps"],app.bundleIdentifier)&&![profile[@"id"] isEqualToString:self.data.selectedID]){[self switchWorkspace:profile[@"id"] manual:NO];break;}
    }
    [self enforceAppRules:app];
}
- (void)dismissRestrictionShield {[self.shield dismiss];self.blockedIdentifier=nil;self.blockedApplication=nil;}
- (void)returnFromShield {
    if(self.previewShield){self.previewShield=NO;self.previewUntil=nil;[self dismissRestrictionShield];[self showStudio:nil];return;}
    [self dismissRestrictionShield];
    if(self.appLockActive&&![self shouldBlock:self.lockedApp[@"id"]]){[self openGuidedApp];return;}
    NSRunningApplication *allowed=self.lastAllowedApp;
    if(allowed&&!allowed.terminated&&![self shouldBlock:allowed.bundleIdentifier]){[allowed unhide];[allowed activateWithOptions:NSApplicationActivateIgnoringOtherApps];return;}
    [self showStudio:nil];
}
- (void)refreshShield {
    if(!self.shield.visible||self.authenticating)return;
    if(self.previewShield){if(self.previewUntil.timeIntervalSinceNow<=0)[self returnFromShield];else[self.shield update];return;}
    NSString *identifier=self.blockedIdentifier;NSDictionary *restriction=[self restrictionForIdentifier:identifier];
    if(!restriction){NSRunningApplication *app=self.blockedApplication;[self dismissRestrictionShield];if(app&&!app.terminated){[app unhide];[app activateWithOptions:NSApplicationActivateIgnoringOtherApps];}return;}
    [self.shield showApp:self.blockedApplication.localizedName?:self.shield.appName reason:restriction[@"reason"] until:restriction[@"until"] returnTitle:[self shieldReturnTitle]];
}
- (void)emergencyAccess {
    if(self.previewShield){[self returnFromShield];return;}
    NSString *identifier=self.blockedIdentifier;NSRunningApplication *application=self.blockedApplication;if(!identifier)return;
    [self authorize:@"Allow this restricted app for five minutes" completion:^(BOOL allowed){if(!allowed)return;self.emergencyOverrides[identifier]=[NSDate dateWithTimeIntervalSinceNow:5*60];[self dismissRestrictionShield];if(application&&!application.terminated){[application unhide];[application activateWithOptions:NSApplicationActivateIgnoringOtherApps];}[self updateLiveUI];}];
}
- (void)authorize:(NSString *)reason completion:(void (^)(BOOL allowed))completion {
    if(self.authenticating){completion(NO);return;}
    self.authenticating=YES;[self.shield prepareForAuthentication:YES];
    LAContext *context=[LAContext new];self.authContext=context;NSError *error=nil;
    void (^finish)(BOOL)=^(BOOL allowed){self.authenticating=NO;self.authContext=nil;[self.shield prepareForAuthentication:NO];completion(allowed);};
    if([context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&error]){
        [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:reason reply:^(BOOL success,NSError *authError){dispatch_async(dispatch_get_main_queue(),^{finish(success);});}];
    }else{
        // A restricted app always has a return path. If owner authentication is unavailable,
        // changes require an explicit confirmation in the studio rather than trapping the user.
        [self showStudio:nil];NSAlert *alert=[NSAlert new];alert.messageText=reason;alert.informativeText=@"macOS owner authentication is unavailable. Confirm explicitly if you need to proceed.";[alert addButtonWithTitle:@"Continue"];[alert addButtonWithTitle:@"Cancel"];
        [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){finish(response==NSAlertFirstButtonReturn);}];
    }
}
- (void)guardLimitChange:(NSString *)reason completion:(void (^)(void))completion {if(!self.protectLimits){completion();return;}[self authorize:reason completion:^(BOOL allowed){if(allowed)completion();}];}
- (void)protectionChanged:(NSButton *)sender {
    BOOL requested=sender.state==NSControlStateValueOn;sender.state=self.protectLimits;[sender setNeedsDisplay:YES];
    void (^apply)(void)=^{self.protectLimits=requested;[NSUserDefaults.standardUserDefaults setBool:requested forKey:@"protectScreenTime"];[self buildStudio];};
    if(!requested&&self.protectLimits)[self guardLimitChange:@"Disable authentication for Screen Time changes" completion:apply];else apply();
}
- (void)configureEnhancedProtection:(id)sender {
    if(self.enhancedRequested&&self.inputGuard.running){[self guardLimitChange:@"Disable enhanced input protection" completion:^{self.enhancedRequested=NO;[self.inputGuard stop];[NSUserDefaults.standardUserDefaults setBool:NO forKey:@"enhancedScreenTime"];[self updateScreenTimeRows];}];return;}
    self.enhancedRequested=YES;[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"enhancedScreenTime"];
    if(![PWInputGuard permissionGranted])[PWInputGuard requestPermission];else[self.inputGuard start];[self updateScreenTimeRows];
}
- (void)previewRestrictionShield:(id)sender {
    if(self.shield.visible)return;self.previewShield=YES;self.previewUntil=[NSDate dateWithTimeIntervalSinceNow:5];
    [self.shield showApp:@"Example application" reason:@"Shield preview" until:self.previewUntil returnTitle:@"Return to Paperwash"];
}
- (void)saveGuidedDuration:(id)sender {NSInteger minutes=self.guidedDurationField.integerValue;if(minutes<1||minutes>240){[self showNotice:@"Choose a duration" detail:@"App Lock can run for 1–240 minutes."];return;}self.guidedMinutes=minutes;[NSUserDefaults.standardUserDefaults setInteger:minutes forKey:@"guidedMinutes"];[self updateLiveUI];}
- (void)openSystemScreenTime:(id)sender {[[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.Screen-Time-Settings.extension"]];}
- (NSString *)limitSummary {if(!self.data.limits.count)return @"Set a daily allowance or scheduled block.";NSUInteger blocked=0;for(NSDictionary *limit in self.data.limits)if([self.data restrictionForApp:limit[@"id"] date:NSDate.date])blocked++;return [NSString stringWithFormat:@"%lu apps configured · %lu currently restricted",(unsigned long)self.data.limits.count,(unsigned long)blocked];}
- (void)manageLimits:(id)sender {[self openScreenTime:nil];}
- (void)addScreenTimeLimit:(id)sender {[self pickApplications:NO title:@"Choose an application to restrict" completion:^(NSArray *apps){if(apps.count)[self editLimit:apps.firstObject];}];}
- (void)editScreenTimeRow:(NSButton *)sender {if(sender.tag>=0&&sender.tag<(NSInteger)self.data.limits.count)[self editLimit:self.data.limits[sender.tag]];}
- (void)pauseScreenTimeRow:(NSButton *)sender {
    if(sender.tag<0||sender.tag>=(NSInteger)self.data.limits.count)return;NSMutableDictionary *limit=self.data.limits[sender.tag];
    if([limit[@"temporaryUntil"] doubleValue]>NSDate.date.timeIntervalSince1970){NSAlert *active=[NSAlert new];active.messageText=[NSString stringWithFormat:@"%@ is paused",limit[@"name"]];active.informativeText=@"End the temporary pause early, or keep it in place. Daily and scheduled restrictions still apply.";[active addButtonWithTitle:@"End pause…"];[active addButtonWithTitle:@"Keep paused"];[active beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn)[self guardLimitChange:@"End a temporary app restriction" completion:^{limit[@"temporaryUntil"]=@0;[self saveProfile];[self buildStudio];[self refreshShield];}];}];return;}
    NSAlert *alert=[NSAlert new];alert.messageText=[NSString stringWithFormat:@"Pause %@",limit[@"name"]];alert.informativeText=@"This app becomes unavailable until the selected time has passed.";NSPopUpButton *choice=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(0,0,260,30) pullsDown:NO];[choice addItemsWithTitles:@[@"5 minutes",@"15 minutes",@"30 minutes",@"1 hour",@"2 hours"]];[choice selectItemAtIndex:2];alert.accessoryView=choice;[alert addButtonWithTitle:@"Pause app"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn){const NSInteger values[]={5,15,30,60,120};NSInteger index=MAX(0,MIN(4,choice.indexOfSelectedItem));limit[@"temporaryUntil"]=@(MAX([limit[@"temporaryUntil"] doubleValue],[NSDate.date timeIntervalSince1970]+values[index]*60));limit[@"enabled"]=@YES;[self saveProfile];[self buildStudio];}}];
}
- (void)editLimit:(NSDictionary *)app {
    NSMutableDictionary *existing=nil;for(NSMutableDictionary *limit in self.data.limits)if([limit[@"id"] isEqualToString:app[@"id"]]){existing=limit;break;}
    NSAlert *alert=[NSAlert new];alert.messageText=[NSString stringWithFormat:@"Screen Time · %@",app[@"name"]];alert.informativeText=@"A daily allowance of 0 means schedule-only restriction. Scheduled hours may cross midnight. Restrictions remain active independently of Insights tracking.";
    NSView *accessory=[[NSView alloc]initWithFrame:NSMakeRect(0,0,330,154)];AddLabel(accessory,@"Daily allowance / minutes",12,NSFontWeightMedium,Ink(),NSMakeRect(0,120,236,20));NSTextField *minutes=Input(accessory,existing?[existing[@"minutes"] stringValue]:@"30",NSMakeRect(247,114,82,30));
    NSButton *enabled=[NSButton checkboxWithTitle:@"Enforce this app restriction" target:nil action:nil];enabled.state=existing?(!existing[@"enabled"]||[existing[@"enabled"] boolValue]):YES;enabled.frame=NSMakeRect(0,84,329,26);[accessory addSubview:enabled];
    NSButton *scheduled=[NSButton checkboxWithTitle:@"Block during scheduled hours" target:nil action:nil];scheduled.state=[existing[@"scheduleEnabled"] boolValue];scheduled.frame=NSMakeRect(0,55,329,24);[accessory addSubview:scheduled];
    AddLabel(accessory,@"From",11,NSFontWeightMedium,Muted(),NSMakeRect(0,28,145,18));AddLabel(accessory,@"Until",11,NSFontWeightMedium,Muted(),NSMakeRect(171,28,153,18));NSTextField *start=Input(accessory,existing[@"blockedStart"]?:@"22:00",NSMakeRect(0,0,154,27));NSTextField *end=Input(accessory,existing[@"blockedEnd"]?:@"07:00",NSMakeRect(171,0,158,27));
    alert.accessoryView=accessory;[alert addButtonWithTitle:@"Save restriction"];[alert addButtonWithTitle:@"Cancel"];if(existing)[alert addButtonWithTitle:@"Remove restriction"];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){
        if(response==NSAlertThirdButtonReturn&&existing){[self guardLimitChange:@"Remove an app restriction" completion:^{[self.data preserveLimitUsageForApp:existing[@"id"]];[self.data.limits removeObject:existing];[self saveProfile];[self buildStudio];[self refreshShield];}];return;}
        if(response!=NSAlertFirstButtonReturn)return;NSInteger allowance=minutes.integerValue;BOOL schedule=scheduled.state==NSControlStateValueOn;
        if(allowance<0||allowance>1440||(!allowance&&!schedule)||(schedule&&(!PWValidTime(start.stringValue)||!PWValidTime(end.stringValue)||[start.stringValue isEqualToString:end.stringValue]))){[self showNotice:@"Check the restriction" detail:@"Enter 0–1440 minutes and, for a scheduled restriction, distinct 24-hour times (HH:mm). Use a daily allowance or a schedule."];return;}
        void (^save)(void)=^{NSMutableDictionary *record=[app mutableCopy];record[@"minutes"]=@(allowance);record[@"enabled"]=@(enabled.state==NSControlStateValueOn);record[@"scheduleEnabled"]=@(schedule);record[@"blockedStart"]=start.stringValue;record[@"blockedEnd"]=end.stringValue;record[@"temporaryUntil"]=existing[@"temporaryUntil"]?:@0;[self.data preserveLimitUsageForApp:record[@"id"]];if(existing)[self.data.limits removeObject:existing];[self.data.limits addObject:record];[self saveProfile];[self buildStudio];[self refreshShield];};
        if(existing)[self guardLimitChange:@"Change Screen Time restrictions" completion:save];else save();
    }];
}
- (void)updateScreenTimeRows {
    if(self.screenTimeOverview)self.screenTimeOverview.stringValue=[self limitSummary];
    if(self.guardStatus)self.guardStatus.stringValue=self.inputGuard.running?@"Enhanced input protection active":self.enhancedRequested?@"Awaiting Accessibility permission":@"Standard access shield active";
    self.guardButton.title=self.inputGuard.running?@"Disable enhanced protection":self.enhancedRequested?@"Check permission…":@"Enable enhanced protection…";[self.guardButton setNeedsDisplay:YES];
    for(NSDictionary *limit in self.data.limits){NSString *identifier=limit[@"id"];NSInteger seconds=[self.data limitSecondsForApp:identifier date:NSDate.date],minutes=[limit[@"minutes"] integerValue];
        self.limitUsageLabels[identifier].stringValue=minutes?[NSString stringWithFormat:@"%@ / %ldm",PWDurationString(seconds),(long)minutes]:@"Schedule only";
        NSDictionary *restriction=[self.data restrictionForApp:identifier date:NSDate.date];NSDate *override=self.emergencyOverrides[identifier];NSString *status;
        if(override&&override.timeIntervalSinceNow>0)status=[NSString stringWithFormat:@"Emergency access · %@",Clock((NSInteger)ceil(override.timeIntervalSinceNow))];
        else if(restriction){NSDateFormatter *format=[NSDateFormatter new];format.dateStyle=NSDateFormatterNoStyle;format.timeStyle=NSDateFormatterShortStyle;status=[NSString stringWithFormat:@"Blocked until %@ · %@",[format stringFromDate:restriction[@"until"]],restriction[@"reason"]];}
        else if(limit[@"enabled"]&&![limit[@"enabled"] boolValue])status=@"Restriction disabled";
        else if([limit[@"scheduleEnabled"] boolValue])status=[NSString stringWithFormat:@"Scheduled block %@–%@",limit[@"blockedStart"],limit[@"blockedEnd"]];
        else status=@"Available within daily allowance";
        self.limitStatusLabels[identifier].stringValue=status;
    }
}

- (void)scheduleEnabledChanged:(NSButton *)sender {if(sender.state&&![self commitSchedule]){sender.state=NSControlStateValueOff;return;}self.profile[@"scheduleEnabled"]=@(sender.state==NSControlStateValueOn);[self saveProfile];self.scheduleMatch=nil;[self evaluateSchedule];}
- (BOOL)commitSchedule {NSString *start=self.scheduleStartField.stringValue,*end=self.scheduleEndField.stringValue;if(!PWValidTime(start)||!PWValidTime(end)||[start isEqualToString:end]){[self showNotice:@"Invalid daily schedule" detail:@"Enter different start and end times in 24-hour HH:mm format."];return NO;}self.profile[@"scheduleStart"]=start;self.profile[@"scheduleEnd"]=end;[self saveProfile];return YES;}
- (void)saveSchedule:(id)sender {if([self commitSchedule]){self.scheduleMatch=nil;[self evaluateSchedule];[self updateLiveUI];}}
- (void)evaluateSchedule {if(self.focusPhase||self.appLockActive||self.screenLocked)return;NSString *match=nil;for(NSDictionary *p in self.data.workspaces)if([p[@"scheduleEnabled"] boolValue]&&PWTimeMatches(p[@"scheduleStart"],p[@"scheduleEnd"],NSDate.date)){match=p[@"id"];break;}if(match&&![match isEqualToString:self.scheduleMatch]&&![match isEqualToString:self.data.selectedID]){self.scheduleMatch=match;[self switchWorkspace:match manual:NO];}else if(match&&![match isEqualToString:self.scheduleMatch]&&!self.workspaceEngaged){self.scheduleMatch=match;[self switchWorkspace:match manual:NO];}else self.scheduleMatch=match;}
- (void)adaptiveChanged:(NSButton *)sender {self.profile[@"adaptive"]=@(sender.state==NSControlStateValueOn);[self saveProfile];[self applyAppearance];[self updateLiveUI];}
- (void)resumeChanged:(NSButton *)sender {self.resumeOnLaunch=sender.state==NSControlStateValueOn;[NSUserDefaults.standardUserDefaults setBool:self.resumeOnLaunch forKey:@"resumeWorkspace"];}
- (void)keepLockedChanged:(NSButton *)sender {self.keepLocked=sender.state==NSControlStateValueOn;[NSUserDefaults.standardUserDefaults setBool:self.keepLocked forKey:@"keepPaperLocked"];}
- (void)screenSleep:(NSNotification *)note {self.screensSleeping=YES;self.lastTick=NSDate.date;}
- (void)screenWake:(NSNotification *)note {self.screensSleeping=NO;self.lastTick=NSDate.date;}
- (void)screenDidLock:(NSNotification *)note {self.screenLocked=YES;self.lastTick=NSDate.date;[self dismissRestrictionShield];self.previewShield=NO;[self.paper setOverlaySuspended:YES];[self applyAppearance];}
- (void)screenDidUnlock:(NSNotification *)note {self.screenLocked=NO;self.lastTick=NSDate.date;[self.paper setOverlaySuspended:NO];[self applyAppearance];[self updateAppearanceControls];[self updateLiveUI];}
- (void)saveGoals:(id)sender {NSInteger daily=self.goalDayField.integerValue,weekly=self.goalWeekField.integerValue;if(daily<1||daily>1440||weekly<1||weekly>10080){[self showNotice:@"Check your goals" detail:@"Enter realistic minutes for a single day and seven days."];return;}self.data.dailyGoal=daily;self.data.weeklyGoal=weekly;[self saveProfile];[self updateInsights];}
- (void)trackingChanged:(NSButton *)sender {self.data.tracking=sender.state==NSControlStateValueOn;[self saveProfile];[self updateInsights];}
- (void)clearActivity:(id)sender {NSAlert *alert=[NSAlert new];alert.messageText=@"Clear local activity history?";alert.informativeText=@"Focus time, app usage, completed sessions and distraction counts will be deleted. Your workspaces and limits will remain.";[alert addButtonWithTitle:@"Clear history"];[alert addButtonWithTitle:@"Cancel"];[alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn){for(NSDictionary *limit in self.data.limits)[self.data preserveLimitUsageForApp:limit[@"id"]];[self.data.activity removeAllObjects];[self saveProfile];[self updateInsights];}}];}
- (void)updateInsights {
    if(!self.insightFocus)return;NSDictionary *today=[self.data today];self.insightFocus.stringValue=PWDurationString([today[@"focus"] integerValue]);self.insightSessions.stringValue=[today[@"sessions"] stringValue]?:@"0";self.insightDistractions.stringValue=[today[@"interruptions"] stringValue]?:@"0";
    NSMutableArray *minutes=[NSMutableArray array],*labels=[NSMutableArray array];NSInteger total=0;NSDateFormatter *format=[NSDateFormatter new];format.dateFormat=@"EEE";
    for(NSInteger i=6;i>=0;i--){NSDate *date=[NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitDay value:-i toDate:NSDate.date options:0];NSInteger m=[self.data.activity[PWDateKey(date)][@"focus"] integerValue]/60;[minutes addObject:@(m)];[labels addObject:[format stringFromDate:date]];total+=m;}
    self.insightWeekly.stringValue=[NSString stringWithFormat:@"%ld / %ld minutes · daily goal %ldm",(long)total,(long)self.data.weeklyGoal,(long)self.data.dailyGoal];self.weekChart.minutes=minutes;self.weekChart.labels=labels;self.weekChart.goal=self.data.dailyGoal;[self.weekChart setNeedsDisplay:YES];
    for(NSView *sub in [self.usageList.subviews copy])[sub removeFromSuperview];NSArray *apps=[today[@"apps"] allValues];apps=[apps sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [b[@"seconds"] compare:a[@"seconds"]];}];
    if(!apps.count)Wrap(self.usageList,self.data.tracking?@"Activity will appear as you work.":@"Local activity tracking is paused.",12,Muted(),NSMakeRect(0,100,367,42));
    NSInteger maxSeconds=apps.count?[apps.firstObject[@"seconds"] integerValue]:1;
    for(NSInteger i=0;i<(NSInteger)MIN(5,apps.count);i++){NSDictionary *app=apps[i];CGFloat y=141-i*31;AddLabel(self.usageList,app[@"name"],12,NSFontWeightMedium,Ink(),NSMakeRect(0,y,180,19));NSTextField *value=AddLabel(self.usageList,PWDurationString([app[@"seconds"] integerValue]),11,NSFontWeightMedium,Muted(),NSMakeRect(290,y,77,18));value.alignment=NSTextAlignmentRight;NSView *bar=[[NSView alloc]initWithFrame:NSMakeRect(0,y-6,367*[app[@"seconds"] doubleValue]/MAX(1,maxSeconds),3)];bar.wantsLayer=YES;bar.layer.cornerRadius=1.5;bar.layer.backgroundColor=Gray(.23).CGColor;[self.usageList addSubview:bar];}
}
- (void)updateLiveUI {
    BOOL active=self.paper.enabled;NSString *paperLabel=active?@"Paper mode on":self.pauseUntil?@"True color paused":@"Paper mode off";self.displayStatus.stringValue=[NSString stringWithFormat:@"%@    ·    %@",paperLabel,[self.profile[@"adaptive"] boolValue]?@"Adaptive appearance":@"Manual appearance"];
    self.paperButton.title=self.paperRequested?@"Disable paper":@"Enable paper";[self.paperButton setNeedsDisplay:YES];self.pauseButton.enabled=self.paperRequested;self.pauseButton.title=self.pauseUntil?Clock((NSInteger)ceil(self.pauseUntil.timeIntervalSinceNow)):@"True color";[self.pauseButton setNeedsDisplay:YES];
    NSInteger seconds=self.focusPhase?(NSInteger)ceil(self.focusEnd.timeIntervalSinceNow):[self.profile[@"focusMinutes"] integerValue]*60;
    self.clockLabel.stringValue=Clock(seconds);self.sessionStatus.stringValue=self.cooldownUntil&&self.cooldownUntil.timeIntervalSinceNow>0?[NSString stringWithFormat:@"Cooldown · %@",Clock((NSInteger)ceil(self.cooldownUntil.timeIntervalSinceNow))]:self.focusPhase?[NSString stringWithFormat:@"%@  ·  %@",self.focusPhase==1?@"Focus active":@"Break",Clock(seconds)]:self.appLockActive?@"App Lock active":@"";
    self.sidebarStatus.stringValue=self.focusPhase?[NSString stringWithFormat:@"%@  %@",self.focusPhase==1?@"Focus":@"Break",Clock(seconds)]:self.appLockActive?@"App Lock active":@"Ready to work";
    self.appModeChoice.enabled=!(self.focusPhase==1&&[self.profile[@"strict"] boolValue]);self.webModeChoice.enabled=!(self.focusPhase==1&&[self.profile[@"strict"] boolValue]);self.domainsField.editable=!(self.focusPhase==1&&[self.profile[@"strict"] boolValue]);self.focusMinutesField.enabled=self.focusPhase==0;self.breakMinutesField.enabled=self.focusPhase==0;self.cooldownField.enabled=self.focusPhase==0;self.strictButton.enabled=self.focusPhase==0;
    self.focusButton.title=self.focusPhase==2?@"End break":self.focusPhase==1?@"End focus":@"Start focus";[self.focusButton setNeedsDisplay:YES];
    if(self.cooldownUntil&&self.cooldownUntil.timeIntervalSinceNow>0)self.focusNote.stringValue=[NSString stringWithFormat:@"Strict cooldown · %@ remaining",Clock((NSInteger)ceil(self.cooldownUntil.timeIntervalSinceNow))];else self.focusNote.stringValue=self.focusPhase==1?@"Focus interval in progress":self.focusPhase==2?@"Take a break":@"Choose a duration and get started";
    self.browserStatus.stringValue=PWBrowserConnected()?@"Chrome connected":@"Chrome not connected";
    self.lockLabel.stringValue=self.lockedApp?(self.appLockActive?[NSString stringWithFormat:@"%@ · %@",self.lockedApp[@"name"],Clock((NSInteger)ceil(self.appLockEnd.timeIntervalSinceNow))]:self.lockedApp[@"name"]):@"Choose an app to work in";self.appLockButton.enabled=self.lockedApp!=nil;self.appLockChoose.enabled=!self.appLockActive;self.appLockButton.title=self.appLockActive?@"Unlock apps":@"Lock to app";[self.appLockButton setNeedsDisplay:YES];[self.appLockChoose setNeedsDisplay:YES];self.limitText.stringValue=[self limitSummary];
    NSString *icon=self.appLockActive?@"lock.fill":self.focusPhase?@"timer":active?@"doc.fill":@"doc";self.status.button.image=[NSImage imageWithSystemSymbolName:icon accessibilityDescription:@"Paperwash"];self.status.button.toolTip=[NSString stringWithFormat:@"Paperwash · %@",self.profile[@"name"]];[self updateScreenTimeRows];
}
- (void)tick:(NSTimer *)timer {
    NSDate *now=NSDate.date;NSTimeInterval elapsed=[now timeIntervalSinceDate:self.lastTick];self.lastTick=now;self.tickCount++;
    NSRunningApplication *foreground=NSWorkspace.sharedWorkspace.frontmostApplication;
    BOOL monitored=PWAppListed(self.data.limits,foreground.bundleIdentifier);
    BOOL activeInput=CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateCombinedSessionState,kCGAnyInputEventType)<120;
    if(!self.screenLocked&&!self.screensSleeping&&elapsed>0&&elapsed<10&&(monitored||activeInput)&&foreground.activationPolicy==NSApplicationActivationPolicyRegular&&![self shouldBlock:foreground.bundleIdentifier]){
        // Restricted-app budgets measure foreground screen time, including passive reading and video.
        [self.data recordApp:foreground seconds:MAX(1,(NSInteger)round(elapsed)) focused:self.focusPhase==1&&activeInput];
    }
    [self advanceFocus];if(self.pauseUntil&&self.pauseUntil.timeIntervalSinceNow<=0){self.pauseUntil=nil;[self applyAppearance];[self updateAppearanceControls];}
    if(self.appLockActive&&self.appLockEnd&&self.appLockEnd.timeIntervalSinceNow<=0)[self endAppLock];
    [self refreshShield];[self enforceAppRules:foreground];
    if(self.tickCount%5==0&&self.enhancedRequested&&!self.inputGuard.running&&[PWInputGuard permissionGranted])[self.inputGuard start];
    if(self.tickCount%5==0){[self publishWebsitePolicy];if(monitored)[self saveProfile];if(self.tab==TabInsights)[self updateInsights];}
    if(self.tickCount%15==0){[self evaluateSchedule];[self saveProfile];}
    if(self.tickCount%60==0&&self.paperRequested&&[self.profile[@"adaptive"] boolValue])[self applyAppearance];
    [self updateLiveUI];
}
- (void)quit:(id)sender {
    BOOL protectedSession=self.appLockActive||self.focusPhase!=0;
    for(NSDictionary *limit in self.data.limits)if(!limit[@"enabled"]||[limit[@"enabled"] boolValue]){protectedSession=YES;break;}
    if(self.protectLimits&&protectedSession){[self authorize:@"Quit Paperwash and stop active restrictions" completion:^(BOOL allowed){if(allowed)[NSApp terminate:nil];}];return;}
    [NSApp terminate:sender];
}
- (void)applicationWillTerminate:(NSNotification *)note {[self.shield dismiss];[self.inputGuard stop];[self.authContext invalidate];self.focusPhase=0;self.workspaceEngaged=NO;self.appLockActive=NO;[self publishWebsitePolicy];[self saveProfile];[self.timer invalidate];[self.paper setActive:NO];if(self.paperKey)UnregisterEventHotKey(self.paperKey);if(self.lockKey)UnregisterEventHotKey(self.lockKey);if(self.colorKey)UnregisterEventHotKey(self.colorKey);if(self.hotkeyHandler)RemoveEventHandler(self.hotkeyHandler);}
@end

int main(int argc,const char *argv[]){@autoreleasepool{
    if(argc==3&&strcmp(argv[1],"--restore-watchdog")==0)return RestoreWatchdog([NSString stringWithUTF8String:argv[2]]);
    NSApplication *app=NSApplication.sharedApplication;[app setActivationPolicy:NSApplicationActivationPolicyRegular];NSMenu *mainMenu=[NSMenu new];NSMenuItem *appItem=[NSMenuItem new];[mainMenu addItem:appItem];NSMenu *appMenu=[NSMenu new];AppDelegate *delegate=[AppDelegate new];NSMenuItem *quit=[appMenu addItemWithTitle:@"Quit Paperwash" action:@selector(quit:) keyEquivalent:@"q"];quit.target=delegate;appItem.submenu=appMenu;app.mainMenu=mainMenu;app.delegate=delegate;[app run];
}return 0;}
