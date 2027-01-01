#import "PaperTheme.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

NSColor *PWGray(CGFloat value){return [NSColor colorWithSRGBRed:value green:value blue:value alpha:1];}
static PWInterfaceMode interfaceMode=PWInterfaceSystem;
static BOOL DarkAppearance(NSAppearance *appearance){
    return [[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqualToString:NSAppearanceNameDarkAqua];
}
void PWSetInterfaceMode(PWInterfaceMode mode){
    interfaceMode=mode>=PWInterfaceSystem&&mode<=PWInterfaceDark?mode:PWInterfaceSystem;
    NSApp.appearance=interfaceMode==PWInterfaceSystem?nil:[NSAppearance appearanceNamed:interfaceMode==PWInterfaceDark?NSAppearanceNameDarkAqua:NSAppearanceNameAqua];
}
PWInterfaceMode PWGetInterfaceMode(void){return interfaceMode;}
NSAppearance *PWInterfaceAppearance(void){return NSApp.effectiveAppearance?:[NSAppearance appearanceNamed:NSAppearanceNameAqua];}
BOOL PWIsDark(void){return DarkAppearance(PWInterfaceAppearance());}
NSColor *PWPair(CGFloat light,CGFloat dark){
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance){
        return PWGray(DarkAppearance(appearance)?dark:light);
    }];
}
#define PW_COLOR(name,light,dark) NSColor *name(void){static NSColor *color;static dispatch_once_t once;dispatch_once(&once,^{color=PWPair(light,dark);});return color;}
PW_COLOR(PWCanvas,.953,.105)
PW_COLOR(PWPanel,.993,.158)
PW_COLOR(PWInk,.115,.93)
PW_COLOR(PWOnInk,.99,.105)
PW_COLOR(PWMute,.40,.67)
PW_COLOR(PWLine,.875,.255)
PW_COLOR(PWSoft,.925,.205)
PW_COLOR(PWRail,.125,.069)
#undef PW_COLOR
NSFont *PWEditorial(CGFloat size){return [NSFont fontWithName:@"Baskerville" size:size]?:[NSFont fontWithName:@"Georgia" size:size]?:[NSFont systemFontOfSize:size weight:NSFontWeightRegular];}
NSFont *PWEditorialItalic(CGFloat size){return [NSFont fontWithName:@"Baskerville-Italic" size:size]?:PWEditorial(size);}
NSImage *PWArt(void){static NSImage *image;static dispatch_once_t once;dispatch_once(&once,^{NSString *path=[NSBundle.mainBundle pathForResource:@"PaperStillLife" ofType:@"jpg"];if(path)image=[[NSImage alloc]initWithContentsOfFile:path];});return image;}
static const char surfaceFillKey,surfaceBorderKey;
static void RefreshSurface(NSView *view){
    NSColor *fill=objc_getAssociatedObject(view,&surfaceFillKey);
    NSColor *border=objc_getAssociatedObject(view,&surfaceBorderKey);
    [PWInterfaceAppearance() performAsCurrentDrawingAppearance:^{
        if(fill)view.layer.backgroundColor=fill.CGColor;
        if(border)view.layer.borderColor=border.CGColor;
    }];
}
void PWStyleSurface(NSView *view,NSColor *fill,CGFloat radius,NSColor *border){
    view.wantsLayer=YES;view.layer.cornerRadius=radius;view.layer.borderWidth=border?1:0;
    if(!fill)view.layer.backgroundColor=nil;
    if(!border)view.layer.borderColor=nil;
    objc_setAssociatedObject(view,&surfaceFillKey,fill,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view,&surfaceBorderKey,border,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    RefreshSurface(view);
}
void PWRefreshTheme(NSView *view){
    if(!view)return;
    RefreshSurface(view);[view setNeedsDisplay:YES];
    for(NSView *child in view.subviews)PWRefreshTheme(child);
}
NSImage *PWSymbol(NSString *name,CGFloat size,NSColor *color){
    if(!name.length)return nil;
    NSImage *symbol=[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];if(!symbol)return nil;
    NSImageSymbolConfiguration *configuration=[NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightMedium];symbol=[symbol imageWithSymbolConfiguration:configuration]?:symbol;
    NSSize dimensions=symbol.size;if(dimensions.width<=0||dimensions.height<=0)return symbol;
    NSImage *ink=[NSImage imageWithSize:dimensions flipped:NO drawingHandler:^BOOL(NSRect rect){
        [symbol drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
        [color setFill];NSRectFillUsingOperation(rect,NSCompositingOperationSourceIn);return YES;
    }];
    ink.cacheMode=NSImageCacheNever;
    return ink;
}
void PWDrawSymbol(NSString *name,NSRect rect,NSColor *color){
    NSImage *image=PWSymbol(name,MIN(NSWidth(rect),NSHeight(rect))*.79,color);if(!image)return;NSSize size=image.size;
    CGFloat ratio=MIN(NSWidth(rect)/MAX(1,size.width),NSHeight(rect)/MAX(1,size.height));ratio=MIN(1,ratio);size.width*=ratio;size.height*=ratio;
    [image drawInRect:NSMakeRect(NSMidX(rect)-size.width/2,NSMidY(rect)-size.height/2,size.width,size.height)];
}
static NSDictionary *Attributes(NSFont *font,NSColor *color,NSTextAlignment alignment){
    NSMutableParagraphStyle *paragraph=[NSMutableParagraphStyle new];paragraph.alignment=alignment;paragraph.lineBreakMode=NSLineBreakByTruncatingTail;
    return @{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:paragraph};
}
static void DrawText(NSString *title,NSRect area,NSFont *font,NSColor *color,NSTextAlignment alignment){
    if(!title.length)return;
    NSDictionary *attrs=Attributes(font,color,alignment);
    CGFloat height=ceil(font.ascender-font.descender+font.leading);
    NSRect rect=NSMakeRect(NSMinX(area),NSMidY(area)-height/2,MAX(0,NSWidth(area)),height+2);
    [title drawWithRect:rect options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingTruncatesLastVisibleLine attributes:attrs context:nil];
}
static void Round(NSRect rect,CGFloat radius,NSColor *color,NSColor *border){
    NSBezierPath *path=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];if(color){[color setFill];[path fill];}if(border){[border setStroke];path.lineWidth=1;[path stroke];}
}
@interface PaperButton ()
@property NSTrackingArea *hoverArea;
@property(readwrite) BOOL hovered;
@end
@implementation PaperButton
- (void)updateTrackingAreas{
    [super updateTrackingAreas];if(self.hoverArea)[self removeTrackingArea:self.hoverArea];
    self.hoverArea=[[NSTrackingArea alloc]initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited|NSTrackingActiveAlways|NSTrackingInVisibleRect owner:self userInfo:nil];[self addTrackingArea:self.hoverArea];
}
- (void)mouseEntered:(NSEvent *)event{self.hovered=YES;[self setNeedsDisplay:YES];}
- (void)mouseExited:(NSEvent *)event{self.hovered=NO;[self setNeedsDisplay:YES];}
- (void)drawRect:(NSRect)dirty{
    NSRect bounds=NSInsetRect(self.bounds,.5,.5);CGFloat w=NSWidth(bounds),h=NSHeight(bounds);
    BOOL selected=self.state==NSControlStateValueOn;BOOL hover=self.enabled&&(self.hovered||self.highlighted);
    NSColor *ink=PWInk(),*muted=PWMute(),*background=nil,*border=nil;
    NSFont *font=self.font?:[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    CGFloat radius=8;
    if(self.style==PWButtonNavigation||self.style==PWButtonWorkspace){
        BOOL workspace=self.style==PWButtonWorkspace;ink=selected?PWGray(.99):PWGray(workspace?.78:.84);muted=PWGray(.62);
        if(selected||hover)background=PWGray(selected?.25:.205);
        Round(bounds,8,background,nil);
        if(selected&&!workspace)Round(NSMakeRect(0,NSMidY(bounds)-10,3,20),1.5,PWGray(.91),nil);
        PWDrawSymbol(self.symbol?:@"circle",NSMakeRect(11,NSMidY(bounds)-11,22,22),ink);
        DrawText(self.title,NSMakeRect(42,0,w-63,h),[NSFont systemFontOfSize:workspace?13:14 weight:selected?NSFontWeightSemibold:NSFontWeightRegular],ink,NSTextAlignmentLeft);
        if(workspace&&selected)PWDrawSymbol(@"checkmark",NSMakeRect(w-25,NSMidY(bounds)-8,16,16),ink);
        return;
    }
    if(self.style==PWButtonTile||self.style==PWButtonMode){
        BOOL tile=self.style==PWButtonTile;radius=tile?13:9;
        background=selected?PWInk():(hover?PWSoft():PWPanel());border=selected?nil:PWLine();ink=selected?PWOnInk():PWInk();muted=selected?PWPair(.76,.32):PWMute();
        if(!self.enabled){background=PWSoft();ink=PWMute();muted=PWMute();}
        Round(bounds,radius,background,border);
        if(tile){
            CGFloat iconY=self.isFlipped?10:h-41,arrowY=self.isFlipped?13:h-33,titleY=self.isFlipped?46:h-68,subtitleY=self.isFlipped?68:h-88;
            Round(NSMakeRect(14,iconY,31,31),8,selected?PWPair(.24,.80):PWSoft(),nil);
            PWDrawSymbol(self.symbol,NSMakeRect(17,iconY+3,25,25),ink);
            PWDrawSymbol(@"arrow.up.right",NSMakeRect(w-32,arrowY,20,20),muted);
            DrawText(self.title,NSMakeRect(14,titleY,w-27,22),[NSFont systemFontOfSize:15 weight:NSFontWeightSemibold],ink,NSTextAlignmentLeft);
            DrawText(self.subtitle,NSMakeRect(14,subtitleY,w-26,20),[NSFont systemFontOfSize:11 weight:NSFontWeightRegular],muted,NSTextAlignmentLeft);
        }else{
            PWDrawSymbol(self.symbol,NSMakeRect(10,NSMidY(bounds)-12,24,24),ink);
            DrawText(self.title,NSMakeRect(40,self.isFlipped?NSMidY(bounds)-21:NSMidY(bounds),w-47,21),[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold],ink,NSTextAlignmentLeft);
            DrawText(self.subtitle,NSMakeRect(40,self.isFlipped?NSMidY(bounds):NSMidY(bounds)-21,w-47,19),[NSFont systemFontOfSize:10 weight:NSFontWeightRegular],muted,NSTextAlignmentLeft);
        }
        return;
    }
    if(self.style==PWButtonFinish){
        background=hover?PWSoft():PWPanel();border=selected?PWInk():PWLine();Round(bounds,9,background,border);
        CGFloat shades[]={.92,.43,.72};CGFloat shade=shades[MAX(0,MIN(2,self.tag))];NSRect swatch=NSMakeRect(12,NSMidY(bounds)-10,20,20);
        Round(swatch,5,PWGray(shade),PWGray(.82));DrawText(self.title,NSMakeRect(39,0,w-44,h),font,self.enabled?ink:muted,NSTextAlignmentLeft);return;
    }
    BOOL filled=self.primary||selected;
    switch(self.style){
        case PWButtonLight: background=hover?PWGray(.89):PWGray(.98);ink=PWGray(.115);break;
        case PWButtonDarkQuiet:background=hover?PWGray(.25):nil;ink=PWGray(.86);break;
        case PWButtonQuiet: background=filled?PWInk():hover?PWSoft():nil;ink=filled?PWOnInk():PWInk();break;
        case PWButtonOutline:background=filled?PWInk():hover?PWSoft():PWPanel();border=filled?nil:PWLine();ink=filled?PWOnInk():PWInk();break;
        default:background=filled?(hover?PWPair(.23,.81):PWInk()):(hover?PWPair(.88,.26):PWSoft());ink=filled?PWOnInk():PWInk();break;
    }
    if(!self.enabled){if(background)background=self.style==PWButtonLight?PWGray(.86):PWSoft();ink=self.style==PWButtonLight?PWGray(.49):self.style==PWButtonDarkQuiet?PWGray(.46):PWMute();}
    Round(bounds,radius,background,border);
    CGFloat icon= self.symbol.length?18:0;CGFloat spacing=icon?7:0;CGFloat right=self.arrow?22:0;
    if(self.leading){if(icon)PWDrawSymbol(self.symbol,NSMakeRect(12,NSMidY(bounds)-9,18,18),ink);
        DrawText(self.title,NSMakeRect(12+icon+spacing,0,w-24-icon-spacing-right,h),font,ink,NSTextAlignmentLeft);
    }else{
        CGFloat titleWidth=MAX(0,MIN(w-12-icon-spacing-right,ceil([self.title sizeWithAttributes:@{NSFontAttributeName:font}].width)+5));
        CGFloat x=(w-icon-spacing-titleWidth-right)/2;
        if(icon)PWDrawSymbol(self.symbol,NSMakeRect(x,NSMidY(bounds)-9,18,18),ink);
        DrawText(self.title,NSMakeRect(x+icon+spacing,0,titleWidth,h),font,ink,NSTextAlignmentCenter);
    }
    if(self.arrow)PWDrawSymbol(@"chevron.right",NSMakeRect(w-25,NSMidY(bounds)-8,16,16),ink);
    if(self.window.firstResponder==self&&self.window.keyWindow){
        NSBezierPath *focus=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds,2.5,2.5) xRadius:radius-1 yRadius:radius-1];[PWGray(.55) setStroke];CGFloat dash[]={3,3};[focus setLineDash:dash count:2 phase:0];[focus stroke];
    }
}
@end
@implementation PWProgressView
- (void)setFraction:(CGFloat)fraction{_fraction=MAX(0,MIN(1,fraction));[self setNeedsDisplay:YES];}
- (void)drawRect:(NSRect)dirty{
    NSRect rect=self.bounds;CGFloat radius=NSHeight(rect)/2;Round(rect,radius,self.dark?PWGray(.30):PWSoft(),nil);rect.size.width*=self.fraction;if(NSWidth(rect)>0)Round(rect,radius,self.dark?PWGray(.92):PWInk(),nil);
}
@end
@implementation PWPhotoView
- (void)drawRect:(NSRect)dirty{
    NSImage *image=self.photo?:PWArt();[PWRail() setFill];NSRectFill(self.bounds);if(!image)return;
    NSSize size=image.size;CGFloat scale=MAX(NSWidth(self.bounds)/MAX(1,size.width),NSHeight(self.bounds)/MAX(1,size.height));
    NSRect draw=NSMakeRect(NSMidX(self.bounds)-size.width*scale/2,NSMidY(self.bounds)-size.height*scale/2,size.width*scale,size.height*scale);
    [image drawInRect:draw fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:@{NSImageHintInterpolation:@(NSImageInterpolationHigh)}];
}
@end
