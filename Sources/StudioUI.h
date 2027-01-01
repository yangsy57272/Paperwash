// Shared view helpers used by the native studio.
static NSTextField *Wrap(NSView *view,NSString *text,CGFloat size,NSColor *color,NSRect frame){
    NSTextField *label=[NSTextField wrappingLabelWithString:text?:@""];label.font=[NSFont systemFontOfSize:size];label.textColor=color;label.frame=frame;[view addSubview:label];return label;
}
static void RuleLine(NSView *view,NSRect frame){NSView *line=[[NSView alloc]initWithFrame:frame];PWStyleSurface(line,PWLine(),0,nil);[view addSubview:line];}
static void DarkLine(NSView *view,NSRect frame){NSView *line=[[NSView alloc]initWithFrame:frame];PWStyleSurface(line,PWGray(.23),0,nil);[view addSubview:line];}
static NSTextField *Input(NSView *view,NSString *value,NSRect frame){
    NSTextField *field=[[NSTextField alloc]initWithFrame:frame];field.stringValue=value?:@"";field.font=[NSFont systemFontOfSize:13];field.bezeled=YES;field.bezelStyle=NSTextFieldRoundedBezel;field.drawsBackground=YES;field.backgroundColor=PWPanel();[view addSubview:field];return field;
}
static NSPopUpButton *Choice(NSView *view,NSArray *names,NSInteger selected,id target,SEL action,NSRect frame){
    NSPopUpButton *button=[[NSPopUpButton alloc]initWithFrame:frame pullsDown:NO];[button addItemsWithTitles:names];if(names.count)[button selectItemAtIndex:MAX(0,MIN((NSInteger)names.count-1,selected))];button.target=target;button.action=action;button.bordered=NO;button.bezelStyle=NSBezelStyleRounded;button.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];PWStyleSurface(button,PWPanel(),8,PWLine());[view addSubview:button];return button;
}
static NSTextField *Editorial(NSView *view,NSString *title,CGFloat size,NSColor *color,NSRect frame){
    NSTextField *label=AddLabel(view,title,size,NSFontWeightRegular,color,frame);label.font=PWEditorial(size);label.lineBreakMode=NSLineBreakByTruncatingTail;return label;
}
static NSTextField *Section(NSView *view,NSString *title,NSRect frame){return AddLabel(view,title,16,NSFontWeightSemibold,PWInk(),frame);}
static NSTextField *SmallLabel(NSView *view,NSString *title,NSRect frame){return AddLabel(view,title,11,NSFontWeightMedium,PWMute(),frame);}
static NSView *Surface(NSView *view,NSRect frame,NSColor *color,CGFloat radius,NSColor *border){NSView *panel=[[NSView alloc]initWithFrame:frame];PWStyleSurface(panel,color,radius,border);[view addSubview:panel];return panel;}
static PaperButton *StyledButton(NSView *parent,NSString *title,NSString *symbol,PWButtonStyle style,id target,SEL action,NSRect frame,BOOL primary){
    PaperButton *button=ActionButton(parent,title,target,action,frame,primary);button.style=style;button.symbol=symbol;return button;
}
static PaperButton *TileButton(NSView *parent,NSString *title,NSString *subtitle,NSString *symbol,PWButtonStyle style,id target,SEL action,NSRect frame){
    PaperButton *button=StyledButton(parent,title,symbol,style,target,action,frame,NO);button.subtitle=subtitle;[button setAccessibilityHelp:subtitle];return button;
}
@interface MonoToggle : PaperButton
@end
@implementation MonoToggle
- (void)drawRect:(NSRect)dirty {
    CGFloat w=NSWidth(self.bounds),h=NSHeight(self.bounds);
    if(self.hovered&&self.enabled){[PWSoft() setFill];[[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,.5,.5) xRadius:8 yRadius:8] fill];}
    NSColor *color=self.enabled?PWInk():PWMute();
    NSMutableParagraphStyle *paragraph=[NSMutableParagraphStyle new];paragraph.lineBreakMode=NSLineBreakByTruncatingTail;
    NSFont *font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];NSDictionary *attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:paragraph};
    [self.title drawWithRect:NSMakeRect(2,h/2-9,MAX(20,w-48),21) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingTruncatesLastVisibleLine attributes:attrs context:nil];
    BOOL on=self.state==NSControlStateValueOn;NSRect track=NSMakeRect(w-38,h/2-10,36,20);
    [(self.enabled?(on?PWInk():PWPair(.78,.36)):PWSoft()) setFill];[[NSBezierPath bezierPathWithRoundedRect:track xRadius:10 yRadius:10]fill];[(on?PWOnInk():PWPair(.99,.77)) setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(track)+(on?18:2),NSMinY(track)+2,16,16)]fill];
}
@end
static PaperButton *Toggle(NSView *view,NSString *title,BOOL on,id target,SEL action,NSRect frame){
    MonoToggle *button=[[MonoToggle alloc]initWithFrame:frame];button.title=title;button.target=target;button.action=action;button.bordered=NO;button.buttonType=NSButtonTypePushOnPushOff;button.state=on?NSControlStateValueOn:NSControlStateValueOff;[view addSubview:button];return button;
}
static NSString *PWDurationString(NSInteger seconds){NSInteger m=MAX(0,seconds/60);return m>=60?[NSString stringWithFormat:@"%ldh %02ldm",(long)(m/60),(long)(m%60)]:[NSString stringWithFormat:@"%ldm",(long)m];}
static NSString *Clock(NSInteger seconds){seconds=MAX(0,seconds);return [NSString stringWithFormat:@"%02ld:%02ld",(long)(seconds/60),(long)(seconds%60)];}

@interface MonoSliderCell : NSSliderCell
@end
@implementation MonoSliderCell
- (void)drawBarInside:(NSRect)rect flipped:(BOOL)flipped {
    NSRect track=NSMakeRect(NSMinX(rect),NSMidY(rect)-2,NSWidth(rect),4);[PWPair(.86,.35)setFill];[[NSBezierPath bezierPathWithRoundedRect:track xRadius:2 yRadius:2]fill];
    double ratio=MAX(0,MIN(1,(self.doubleValue-self.minValue)/MAX(.0001,self.maxValue-self.minValue)));track.size.width*=ratio;[PWInk() setFill];if(track.size.width>0)[[NSBezierPath bezierPathWithRoundedRect:track xRadius:2 yRadius:2]fill];
}
- (void)drawKnob:(NSRect)rect {
    NSRect knob=NSMakeRect(NSMidX(rect)-7.5,NSMidY(rect)-7.5,15,15);NSBezierPath *path=[NSBezierPath bezierPathWithOvalInRect:knob];[PWPanel() setFill];[path fill];[PWInk() setStroke];path.lineWidth=1.6;[path stroke];
}
@end

@interface WorkspaceButton : PaperButton
@end
@implementation WorkspaceButton
@end

@interface FocusDial : NSView
@property(nonatomic) CGFloat fraction;
@end
@implementation FocusDial
- (void)setFraction:(CGFloat)fraction{_fraction=MAX(0,MIN(1,fraction));[self setNeedsDisplay:YES];}
- (void)drawRect:(NSRect)dirty {
    CGFloat radius=MIN(NSWidth(self.bounds),NSHeight(self.bounds))/2-8;NSPoint center=NSMakePoint(NSMidX(self.bounds),NSMidY(self.bounds));
    NSBezierPath *base=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x-radius,center.y-radius,radius*2,radius*2)];base.lineWidth=5;[PWSoft() setStroke];[base stroke];
    if(self.fraction>.001){
        NSBezierPath *arc=[NSBezierPath bezierPath];[arc appendBezierPathWithArcWithCenter:center radius:radius startAngle:90 endAngle:90-360*self.fraction clockwise:YES];arc.lineWidth=5;arc.lineCapStyle=NSLineCapStyleRound;[PWInk() setStroke];[arc stroke];
    }
    CGFloat ring=radius-15;
    [PWLine() setStroke];NSBezierPath *inner=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x-ring,center.y-ring,ring*2,ring*2)];inner.lineWidth=.7;[inner stroke];
}
@end

@interface WeekChart : NSView
@property NSArray<NSNumber *> *minutes;
@property NSArray<NSString *> *labels;
@property NSInteger goal;
@end
@implementation WeekChart
- (void)drawRect:(NSRect)dirty {
    if(self.minutes.count!=7||self.labels.count!=7)return;
    CGFloat width=self.bounds.size.width,height=self.bounds.size.height,bottom=28,top=25,barHeight=MAX(35,height-bottom-top),step=(width-18)/7;
    NSInteger maximum=MAX(1,self.goal);for(NSNumber *value in self.minutes)maximum=MAX(maximum,value.integerValue);
    for(NSUInteger i=0;i<=4;i++){
        CGFloat y=bottom+barHeight*i/4.0;NSBezierPath *grid=[NSBezierPath bezierPath];[grid moveToPoint:NSMakePoint(0,y)];[grid lineToPoint:NSMakePoint(width,y)];[PWLine() setStroke];grid.lineWidth=1;[grid stroke];
    }
    CGFloat goalY=bottom+barHeight*MIN(1,(CGFloat)self.goal/maximum);NSBezierPath *goalLine=[NSBezierPath bezierPath];[goalLine moveToPoint:NSMakePoint(0,goalY)];[goalLine lineToPoint:NSMakePoint(width,goalY)];CGFloat dash[]={4,4};[goalLine setLineDash:dash count:2 phase:0];[PWGray(.53) setStroke];[goalLine stroke];
    for(NSInteger i=0;i<7;i++){
        CGFloat x=9+step*i,minute=[self.minutes[i] doubleValue],bar=MAX(2,barHeight*minute/maximum),barW=step*.48;
        [(i==6?PWInk():PWPair(.67,.47)) setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+(step-barW)/2,bottom,barW,bar) xRadius:MIN(5,bar/2) yRadius:MIN(5,bar/2)] fill];
        NSDictionary *attr=@{NSFontAttributeName:[NSFont systemFontOfSize:11 weight:i==6?NSFontWeightSemibold:NSFontWeightRegular],NSForegroundColorAttributeName:i==6?PWInk():PWMute()};NSString *label=self.labels[i];[label drawAtPoint:NSMakePoint(x+(step-[label sizeWithAttributes:attr].width)/2,5) withAttributes:attr];
        if(minute>0){NSString *value=[NSString stringWithFormat:@"%.0fm",minute];[value drawAtPoint:NSMakePoint(x+(step-[value sizeWithAttributes:attr].width)/2,bottom+bar+4) withAttributes:attr];}
    }
}
@end

@interface PWCommandRow : NSTableRowView
@end
@implementation PWCommandRow
- (void)drawSelectionInRect:(NSRect)dirtyRect {
    if(self.selectionHighlightStyle==NSTableViewSelectionHighlightStyleNone)return;
    [PWSoft() setFill];[[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,2,2) xRadius:8 yRadius:8] fill];
}
@end
