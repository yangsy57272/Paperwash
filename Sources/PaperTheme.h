#import <Cocoa/Cocoa.h>

extern NSColor *PWGray(CGFloat value);
extern NSColor *PWPair(CGFloat light,CGFloat dark);
extern NSColor *PWOnInk(void);
extern NSColor *PWCanvas(void);
extern NSColor *PWPanel(void);
extern NSColor *PWInk(void);
extern NSColor *PWMute(void);
extern NSColor *PWLine(void);
extern NSColor *PWSoft(void);
extern NSColor *PWRail(void);
typedef NS_ENUM(NSInteger, PWInterfaceMode) {
    PWInterfaceSystem, PWInterfaceLight, PWInterfaceDark
};
extern void PWSetInterfaceMode(PWInterfaceMode mode);
extern PWInterfaceMode PWGetInterfaceMode(void);
extern NSAppearance *PWInterfaceAppearance(void);
extern BOOL PWIsDark(void);
extern void PWRefreshTheme(NSView *view);
extern NSFont *PWEditorial(CGFloat size);
extern NSFont *PWEditorialItalic(CGFloat size);
extern NSImage *PWArt(void);
extern NSImage *PWSymbol(NSString *name,CGFloat size,NSColor *color);
extern void PWDrawSymbol(NSString *name,NSRect rect,NSColor *color);
extern void PWStyleSurface(NSView *view,NSColor *fill,CGFloat radius,NSColor *border);

typedef NS_ENUM(NSInteger, PWButtonStyle) {
    PWButtonRegular, PWButtonQuiet, PWButtonOutline, PWButtonLight, PWButtonDarkQuiet,
    PWButtonNavigation, PWButtonWorkspace, PWButtonTile, PWButtonMode, PWButtonFinish
};

@interface PaperButton : NSButton
@property BOOL primary;
@property PWButtonStyle style;
@property BOOL leading,arrow;
@property NSString *symbol,*subtitle;
@property(readonly) BOOL hovered;
@end

@interface PWProgressView : NSView
@property(nonatomic) CGFloat fraction;
@property BOOL dark;
@end

@interface PWPhotoView : NSView
@property NSImage *photo;
@end
