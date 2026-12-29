// StudioUI is included by main.m after the shared drawing and display helpers.
static NSColor *Gray(CGFloat shade){return RGB(shade,shade,shade,1);}
static NSTextField *Wrap(NSView *view,NSString *text,CGFloat size,NSColor *color,NSRect frame){
    NSTextField *label=[NSTextField wrappingLabelWithString:text];label.font=[NSFont systemFontOfSize:size];label.textColor=color;label.frame=frame;[view addSubview:label];return label;
}
static void RuleLine(NSView *view,NSRect frame){NSView *line=[[NSView alloc]initWithFrame:frame];line.wantsLayer=YES;line.layer.backgroundColor=Gray(.89).CGColor;[view addSubview:line];}
static NSTextField *Input(NSView *view,NSString *value,NSRect frame){NSTextField *field=[[NSTextField alloc]initWithFrame:frame];field.stringValue=value?:@"";field.font=[NSFont systemFontOfSize:13];[view addSubview:field];return field;}
static NSPopUpButton *Choice(NSView *view,NSArray *names,NSInteger selected,id target,SEL action,NSRect frame){NSPopUpButton *button=[[NSPopUpButton alloc]initWithFrame:frame pullsDown:NO];[button addItemsWithTitles:names];[button selectItemAtIndex:MAX(0,MIN((NSInteger)names.count-1,selected))];button.target=target;button.action=action;button.bordered=NO;button.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];[view addSubview:button];return button;}
@interface MonoToggle : PaperButton
@end
@implementation MonoToggle
- (void)drawRect:(NSRect)dirty {
    NSRect rect=NSInsetRect(self.bounds,.5,.5);NSBezierPath *border=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:8 yRadius:8];[Gray(.98)setFill];[border fill];[Gray(.85)setStroke];[border stroke];
    NSColor *color=self.enabled?Ink():Muted();NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium],NSForegroundColorAttributeName:color};
    NSSize size=[self.title sizeWithAttributes:attrs];[self.title drawInRect:NSMakeRect(12,NSMidY(rect)-size.height/2,MAX(20,NSWidth(rect)-62),size.height) withAttributes:attrs];
    BOOL on=self.state==NSControlStateValueOn;NSRect track=NSMakeRect(NSWidth(rect)-43,NSMidY(rect)-9,32,18);[(on?Gray(.13):Gray(.82)) setFill];[[NSBezierPath bezierPathWithRoundedRect:track xRadius:9 yRadius:9]fill];[NSColor.whiteColor setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(track)+(on?16:2),NSMinY(track)+2,14,14)]fill];
}
@end
static PaperButton *Toggle(NSView *view,NSString *title,BOOL on,id target,SEL action,NSRect frame){MonoToggle *button=[[MonoToggle alloc]initWithFrame:frame];button.title=title;button.target=target;button.action=action;button.bordered=NO;button.buttonType=NSButtonTypePushOnPushOff;button.state=on?NSControlStateValueOn:NSControlStateValueOff;[view addSubview:button];return button;}
static NSString *PWDurationString(NSInteger seconds){NSInteger m=MAX(0,seconds/60);return m>=60?[NSString stringWithFormat:@"%ldh %02ldm",(long)(m/60),(long)(m%60)]:[NSString stringWithFormat:@"%ldm",(long)m];}
static NSString *Clock(NSInteger seconds){seconds=MAX(0,seconds);return [NSString stringWithFormat:@"%02ld:%02ld",(long)(seconds/60),(long)(seconds%60)];}

@interface MonoSliderCell : NSSliderCell
@end
@implementation MonoSliderCell
- (void)drawBarInside:(NSRect)rect flipped:(BOOL)flipped {
    NSRect track=NSMakeRect(NSMinX(rect),NSMidY(rect)-2,NSWidth(rect),4);[Gray(.87)setFill];[[NSBezierPath bezierPathWithRoundedRect:track xRadius:2 yRadius:2]fill];
    double ratio=(self.doubleValue-self.minValue)/MAX(.0001,self.maxValue-self.minValue);track.size.width*=ratio;[Gray(.17)setFill];[[NSBezierPath bezierPathWithRoundedRect:track xRadius:2 yRadius:2]fill];
}
- (void)drawKnob:(NSRect)rect {NSRect knob=NSMakeRect(NSMidX(rect)-7,NSMidY(rect)-7,14,14);[Gray(.12)setFill];[[NSBezierPath bezierPathWithOvalInRect:knob]fill];}
@end

@interface WorkspaceButton : PaperButton
@property NSString *symbol;
@end
@implementation WorkspaceButton
- (void)drawRect:(NSRect)dirty {
    BOOL active=self.state==NSControlStateValueOn;NSRect rect=NSInsetRect(self.bounds,.7,.7);
    if(active||self.highlighted){[(active?Gray(.10):Gray(.90)) setFill];[[NSBezierPath bezierPathWithRoundedRect:rect xRadius:9 yRadius:9]fill];}
    NSColor *color=active?NSColor.whiteColor:Ink();
    [color setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(17,NSMidY(rect)-3,6,6)] fill];
    NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:14 weight:active?NSFontWeightSemibold:NSFontWeightMedium],NSForegroundColorAttributeName:color};
    [self.title drawInRect:NSMakeRect(34,NSMidY(rect)-10,NSWidth(rect)-40,20) withAttributes:attrs];
}
@end

@interface WeekChart : NSView
@property NSArray<NSNumber *> *minutes;
@property NSArray<NSString *> *labels;
@property NSInteger goal;
@end
@implementation WeekChart
- (void)drawRect:(NSRect)dirty {
    CGFloat width=self.bounds.size.width,height=self.bounds.size.height;CGFloat bottom=24,top=20,barHeight=height-bottom-top,step=(width-30)/7;
    NSInteger maxValue=MAX(1,self.goal);for(NSNumber *v in self.minutes)maxValue=MAX(maxValue,v.integerValue);
    CGFloat goalY=bottom+barHeight*MIN(1,(CGFloat)self.goal/maxValue);[Gray(.73)setStroke];NSBezierPath *line=[NSBezierPath bezierPath];[line moveToPoint:NSMakePoint(6,goalY)];[line lineToPoint:NSMakePoint(width-6,goalY)];CGFloat dash[]={3,4};[line setLineDash:dash count:2 phase:0];[line stroke];
    for(NSInteger i=0;i<7;i++){
        CGFloat x=15+step*i+step*.17,v=[self.minutes[i] doubleValue],h=MAX(2,barHeight*v/maxValue);[Gray(i==6?.1:.64)setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x,bottom,step*.66,h) xRadius:4 yRadius:4]fill];
        NSDictionary *attr=@{NSFontAttributeName:[NSFont systemFontOfSize:11],NSForegroundColorAttributeName:Muted()};NSString *label=self.labels[i];[label drawAtPoint:NSMakePoint(x+(step*.66-[label sizeWithAttributes:attr].width)/2,4) withAttributes:attr];
    }
}
@end
