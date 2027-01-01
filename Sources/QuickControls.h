// The menu bar and Studio share one workspace, display and restriction engine.
- (void)populateQuickWorkspaces {
    [self.quickWorkspaceChoice removeAllItems];
    for(NSDictionary *workspace in self.data.workspaces){
        NSMenuItem *item=[[NSMenuItem alloc]initWithTitle:workspace[@"name"] action:nil keyEquivalent:@""];
        item.representedObject=workspace[@"id"];
        item.image=PWSymbol(workspace[@"icon"]?:@"square.grid.2x2",13,PWMute());
        [self.quickWorkspaceChoice.menu addItem:item];
    }
    self.quickWorkspaceIDs=[self.data.workspaces valueForKey:@"id"];
}
- (void)quickWorkspaceChanged:(NSPopUpButton *)sender {
    NSString *identifier=sender.selectedItem.representedObject;
    if(identifier)[self switchWorkspace:identifier manual:YES];
    [self refreshQuickMenu];
}
- (void)populateQuickApplications {
    [self.quickAppChoice removeAllItems];
    NSMutableArray *apps=[NSMutableArray array];
    if(self.lockedApp)[apps addObject:self.lockedApp];
    NSMutableArray *candidates=[self.desk.pinnedApps mutableCopy]?:[NSMutableArray array];
    [candidates addObjectsFromArray:self.profile[@"apps"]?:@[]];
    for(NSRunningApplication *application in NSWorkspace.sharedWorkspace.runningApplications){
        if(application.activationPolicy!=NSApplicationActivationPolicyRegular||!application.bundleURL)continue;
        NSDictionary *record=PWAppRecord(application.bundleURL);
        if(record)[candidates addObject:record];
    }
    for(NSDictionary *record in candidates){
        if(PWAppListed(apps,record[@"id"])||[record[@"id"] isEqualToString:PaperwashBundleID])continue;
        NSDictionary *app=record;
        if(!app[@"path"]){
            NSURL *url=[NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:app[@"id"]];
            app=url?PWAppRecord(url):nil;
        }
        if(app&&apps.count<18)[apps addObject:app];
    }
    if(!self.lockedApp)[self.quickAppChoice addItemWithTitle:@"Choose an app…"];
    for(NSDictionary *app in apps){
        NSMenuItem *item=[[NSMenuItem alloc]initWithTitle:app[@"name"] action:nil keyEquivalent:@""];
        item.representedObject=app;
        [self.quickAppChoice.menu addItem:item];
    }
    [self.quickAppChoice.menu addItem:NSMenuItem.separatorItem];
    [self.quickAppChoice addItemWithTitle:@"Other application…"];
    self.quickAppChoice.lastItem.representedObject=@"other";
}
- (void)selectQuickLockApplication:(NSDictionary *)app {
    if(!app||self.appLockActive)return;
    self.lockedApp=app;
    if(!self.demoMode)[NSUserDefaults.standardUserDefaults setObject:app forKey:@"lockedApp"];
    [self populateQuickApplications];
    [self updateLiveUI];
}
- (void)quickAppChanged:(NSPopUpButton *)sender {
    if(self.appLockActive){[self refreshQuickMenu];return;}
    id choice=sender.selectedItem.representedObject;
    if([choice isKindOfClass:NSDictionary.class]){[self selectQuickLockApplication:choice];return;}
    if(![choice isEqual:@"other"])return;
    [self.quickPopover close];
    [NSApp activateIgnoringOtherApps:YES];
    NSOpenPanel *panel=[NSOpenPanel openPanel];
    panel.title=@"Choose the app to stay in";
    panel.prompt=@"Choose";
    panel.canChooseFiles=YES;panel.canChooseDirectories=NO;panel.allowsMultipleSelection=NO;
    panel.allowedFileTypes=@[@"app"];
    panel.directoryURL=[NSURL fileURLWithPath:@"/Applications" isDirectory:YES];
    [panel beginWithCompletionHandler:^(NSModalResponse response){
        if(response==NSModalResponseOK)[self selectQuickLockApplication:PWAppRecord(panel.URL)];
        [self openQuickControls:nil];
    }];
}
- (void)quickLockDurationChanged:(NSPopUpButton *)sender {
    if(self.appLockActive){[self refreshQuickMenu];return;}
    NSInteger minutes=[sender.selectedItem.representedObject integerValue];
    if(minutes<1||minutes>240)return;
    self.guidedMinutes=minutes;
    if(!self.demoMode)[NSUserDefaults.standardUserDefaults setInteger:minutes forKey:@"guidedMinutes"];
    self.guidedDurationField.integerValue=minutes;
    [self updateLiveUI];
}
- (void)populateQuickLockDurations {
    NSMutableArray *durations=[@[@15,@25,@45,@60] mutableCopy];
    if(![durations containsObject:@(self.guidedMinutes)])[durations addObject:@(self.guidedMinutes)];
    [durations sortUsingSelector:@selector(compare:)];
    [self.quickLockDurationChoice removeAllItems];
    for(NSNumber *duration in durations){
        [self.quickLockDurationChoice addItemWithTitle:[NSString stringWithFormat:@"%@ min",duration]];
        self.quickLockDurationChoice.lastItem.representedObject=duration;
    }
}
- (void)quickFocusPresetChanged:(NSButton *)sender {
    if(self.focusPhase)return;
    self.profile[@"focusMinutes"]=@(sender.tag);
    self.focusMinutesField.integerValue=sender.tag;
    [self saveProfile];[self updateLiveUI];
}
- (void)quickFocusPressed:(id)sender {
    if(self.focusPhase){[self toggleFocus:nil];return;}
    [self startFocusWithMinutes:[self.profile[@"focusMinutes"] integerValue]
                         breaks:[self.profile[@"breakMinutes"] integerValue]
                       cooldown:[self.profile[@"cooldown"] integerValue]];
}
- (void)quickLockPressed:(id)sender {
    if(!self.lockedApp)return;
    [self.quickPopover close];
    [self toggleAppLock:nil];
}
- (NSView *)buildQuickControls {
    const CGFloat width=388,pad=14,inside=width-pad*2;
    CGFloat height=567+(self.quickFineTune?142:0),y=height-pad;
    NSView *view=[[NSView alloc]initWithFrame:NSMakeRect(0,0,width,height)];
    PWStyleSurface(view,PWCanvas(),0,nil);

    y-=72;
    NSView *header=Surface(view,NSMakeRect(pad,y,inside,72),PWGray(.125),12,nil);
    header.layer.masksToBounds=YES;
    PWPhotoView *photo=[[PWPhotoView alloc]initWithFrame:NSMakeRect(inside-144,0,144,72)];
    [header addSubview:photo];
    NSView *fade=[[NSView alloc]initWithFrame:NSMakeRect(inside-144,0,42,72)];
    fade.wantsLayer=YES;
    CAGradientLayer *gradient=[CAGradientLayer layer];gradient.frame=fade.bounds;
    gradient.colors=@[(id)PWGray(.125).CGColor,(id)[PWGray(.125) colorWithAlphaComponent:0].CGColor];
    gradient.startPoint=CGPointMake(0,.5);gradient.endPoint=CGPointMake(1,.5);
    [fade.layer addSublayer:gradient];[header addSubview:fade];
    Editorial(header,@"paperwash.",30,PWGray(.98),NSMakeRect(14,30,204,40));
    self.quickStatus=AddLabel(header,@"",12,NSFontWeightMedium,PWGray(.76),NSMakeRect(16,10,205,20));
    self.quickStatus.lineBreakMode=NSLineBreakByTruncatingTail;

    y-=42;
    AddLabel(view,@"Workspace",13,NSFontWeightSemibold,PWInk(),NSMakeRect(pad+2,y+4,98,25));
    self.quickWorkspaceChoice=Choice(view,@[],0,self,@selector(quickWorkspaceChanged:),NSMakeRect(118,y,256,32));
    [self.quickWorkspaceChoice setAccessibilityLabel:@"Switch workspace"];
    [self populateQuickWorkspaces];

    y-=31;
    Section(view,@"Display",NSMakeRect(pad+2,y,112,23));
    self.quickDisplayStatus=SmallLabel(view,@"",NSMakeRect(144,y,inside-130,22));
    self.quickDisplayStatus.alignment=NSTextAlignmentRight;
    self.quickDisplayStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    NSArray *names=PWToneNames(),*symbols=@[@"doc.text",@"circle.lefthalf.filled",@"sun.horizon",@"sunset",@"moon.stars",@"flame"];
    NSMutableArray *tones=[NSMutableArray array];
    CGFloat toneWidth=(inside-12)/3;
    for(NSInteger row=0;row<2;row++){
        y-=40;
        for(NSInteger column=0;column<3;column++){
            NSInteger index=row*3+column;
            PaperButton *button=StyledButton(view,names[index],symbols[index],PWButtonOutline,self,@selector(toneButtonChanged:),NSMakeRect(pad+column*(toneWidth+6),y,toneWidth,34),NO);
            button.font=[NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
            button.tag=index;[tones addObject:button];
        }
    }
    self.quickToneButtons=tones;
    y-=39;
    self.quickPauseButton=StyledButton(view,@"30s true color",@"sun.max",PWButtonQuiet,self,@selector(temporaryColor:),NSMakeRect(pad,y,174,31),NO);
    PaperButton *tune=StyledButton(view,self.quickFineTune?@"Hide adjustments":@"Fine tune",self.quickFineTune?@"chevron.up":@"slider.horizontal.3",PWButtonOutline,self,@selector(toggleQuickFineTune:),NSMakeRect(inside+pad-174,y,174,31),NO);
    tune.toolTip=@"Adjust this workspace’s warmth, matte, grain and dimming";
    self.quickSliders=@[];self.quickValues=@[];
    if(self.quickFineTune){
        y-=142;
        NSView *adjustments=Surface(view,NSMakeRect(pad,y,inside,132),PWPanel(),11,PWLine());
        NSArray *labels=@[@"Warmth",@"Matte",@"Grain",@"Dimming"];
        NSMutableArray *sliders=[NSMutableArray array],*values=[NSMutableArray array];
        for(NSInteger i=0;i<4;i++){
            CGFloat rowY=101-i*30;
            AddLabel(adjustments,labels[i],12,NSFontWeightMedium,PWInk(),NSMakeRect(11,rowY,68,23));
            NSSlider *slider=[[NSSlider alloc]initWithFrame:NSMakeRect(84,rowY,inside-145,23)];
            slider.cell=[MonoSliderCell new];slider.minValue=0;slider.maxValue=1;slider.continuous=YES;slider.tag=i+1;
            slider.target=self;slider.action=@selector(quickSliderChanged:);[slider setAccessibilityLabel:labels[i]];
            [adjustments addSubview:slider];[sliders addObject:slider];
            NSTextField *value=SmallLabel(adjustments,@"",NSMakeRect(inside-57,rowY+1,45,22));value.alignment=NSTextAlignmentRight;
            [values addObject:value];
        }
        self.quickSliders=sliders;self.quickValues=values;
    }

    y-=131;
    NSView *focus=Surface(view,NSMakeRect(pad,y,inside,119),PWPanel(),13,PWLine());
    Section(focus,@"Focus",NSMakeRect(14,90,110,23));
    self.quickFocusNote=SmallLabel(focus,@"",NSMakeRect(113,90,inside-128,23));
    self.quickFocusNote.alignment=NSTextAlignmentRight;self.quickFocusNote.lineBreakMode=NSLineBreakByTruncatingTail;
    self.quickFocusClock=AddLabel(focus,@"25:00",36,NSFontWeightLight,PWInk(),NSMakeRect(13,46,180,45));
    self.quickFocusClock.font=[NSFont monospacedDigitSystemFontOfSize:36 weight:NSFontWeightLight];
    self.quickFocusButton=StyledButton(focus,@"Start focus",@"play.fill",PWButtonRegular,self,@selector(quickFocusPressed:),NSMakeRect(inside-156,50,142,35),YES);
    self.quickFocusProgress=[[PWProgressView alloc]initWithFrame:NSMakeRect(14,42,inside-28,3)];[focus addSubview:self.quickFocusProgress];
    NSMutableArray *presets=[NSMutableArray array];
    NSArray *durations=@[@15,@25,@45,@60];CGFloat presetWidth=(inside-28-18)/4;
    for(NSInteger i=0;i<4;i++){
        PaperButton *button=StyledButton(focus,[NSString stringWithFormat:@"%@ min",durations[i]],nil,PWButtonOutline,self,@selector(quickFocusPresetChanged:),NSMakeRect(14+i*(presetWidth+6),8,presetWidth,27),NO);
        button.tag=[durations[i] integerValue];button.font=[NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
        [presets addObject:button];
    }
    self.quickFocusPresets=presets;

    y-=98;
    NSView *lock=Surface(view,NSMakeRect(pad,y,inside,88),PWPanel(),13,PWLine());
    Section(lock,@"App Lock",NSMakeRect(14,54,108,25));
    self.quickLockStatus=SmallLabel(lock,@"",NSMakeRect(124,54,inside-138,25));
    self.quickLockStatus.alignment=NSTextAlignmentRight;self.quickLockStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    self.quickLockDurationChoice=Choice(lock,@[],0,self,@selector(quickLockDurationChanged:),NSMakeRect(inside-112,53,98,27));
    self.quickLockDurationChoice.font=[NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    [self.quickLockDurationChoice setAccessibilityLabel:@"App Lock duration"];[self populateQuickLockDurations];
    self.quickAppChoice=Choice(lock,@[],0,self,@selector(quickAppChanged:),NSMakeRect(14,11,inside-140,33));
    [self.quickAppChoice setAccessibilityLabel:@"App to lock to"];[self populateQuickApplications];
    self.quickLockButton=StyledButton(lock,@"Lock to app",@"lock",PWButtonOutline,self,@selector(quickLockPressed:),NSMakeRect(inside-119,11,105,33),NO);
    self.quickLockButton.font=[NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];

    y-=46;
    NSView *theme=Surface(view,NSMakeRect(pad,y,222,36),PWPanel(),10,PWLine());
    NSArray *themeNames=@[@"System",@"Light",@"Dark"];
    NSMutableArray *themeButtons=[NSMutableArray array];
    for(NSInteger i=0;i<3;i++){
        PaperButton *button=StyledButton(theme,themeNames[i],nil,PWButtonQuiet,self,@selector(interfaceButtonChanged:),NSMakeRect(3+i*72,3,70,30),NO);
        button.tag=i;button.font=[NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
        [button setAccessibilityLabel:[themeNames[i] stringByAppendingString:@" interface appearance"]];
        [themeButtons addObject:button];
    }
    self.quickThemeButtons=themeButtons;
    PaperButton *studio=StyledButton(view,@"Open Studio",@"arrow.up.right",PWButtonRegular,self,@selector(showStudio:),NSMakeRect(inside+pad-128,y,128,36),YES);
    studio.font=[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    studio.toolTip=@"Open the full Paperwash Studio";
    [self refreshQuickMenu];
    return view;
}
- (void)layoutQuickPopover {
    NSView *controls=[self buildQuickControls];
    NSScreen *screen=self.status.button.window.screen?:NSScreen.mainScreen;
    CGFloat height=MIN(NSHeight(controls.bounds),MAX(260,NSHeight(screen.visibleFrame)-26));
    NSView *container=controls;
    if(height<NSHeight(controls.bounds)){
        NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(0,0,NSWidth(controls.bounds),height)];
        scroll.drawsBackground=NO;scroll.hasVerticalScroller=YES;scroll.scrollerStyle=NSScrollerStyleOverlay;scroll.autohidesScrollers=YES;
        scroll.documentView=controls;
        [scroll.contentView scrollToPoint:NSMakePoint(0,NSHeight(controls.bounds)-height)];
        [scroll reflectScrolledClipView:scroll.contentView];container=scroll;
    }
    self.quickPopover.contentViewController.view=container;
    self.quickPopover.contentSize=container.frame.size;
}
- (void)toggleQuickFineTune:(id)sender {
    self.quickFineTune=!self.quickFineTune;
    if(!self.demoMode)[NSUserDefaults.standardUserDefaults setBool:self.quickFineTune forKey:@"quickFineTune"];
    [self layoutQuickPopover];
}
- (void)openQuickControls:(id)sender {
    if(self.quickPopover.shown){[self.quickPopover close];return;}
    self.quickPopover=[NSPopover new];
    self.quickPopover.contentViewController=[NSViewController new];
    self.quickPopover.behavior=NSPopoverBehaviorTransient;
    self.quickPopover.appearance=PWInterfaceAppearance();
    [self layoutQuickPopover];
    [self.quickPopover showRelativeToRect:self.status.button.bounds ofView:self.status.button preferredEdge:NSRectEdgeMinY];
}
- (void)showQuickMenu:(id)sender {
    if(NSApp.currentEvent.type==NSEventTypeRightMouseUp){
        [self.quickPopover close];[self menuNeedsUpdate:self.menu];
        [self.menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0,NSHeight(self.status.button.bounds)) inView:self.status.button];
    }else [self openQuickControls:nil];
}
- (void)refreshQuickMenu {
    if(!self.quickStatus||self.updatingQuickUI)return;
    self.updatingQuickUI=YES;
    NSString *mode=self.paperRequested?self.profile[@"toneMode"]:@"color";
    self.quickStatus.stringValue=[NSString stringWithFormat:@"%@  ·  %@",self.profile[@"name"],self.focusPhase==1?@"Focusing":self.focusPhase==2?@"On a break":self.appLockActive?@"App Lock":@"Ready"];
    self.quickDisplayStatus.stringValue=self.pauseUntil?@"True color paused":self.autoColorPaused&&self.paperRequested?@"Color exception":self.paperRequested?[NSString stringWithFormat:@"%@ active",PWToneName(mode)]:@"True color";
    for(PaperButton *button in self.quickToneButtons){button.state=[PWToneIDs()[button.tag] isEqualToString:mode];[button setNeedsDisplay:YES];}
    self.quickPauseButton.enabled=self.paperRequested;
    self.quickPauseButton.title=self.pauseUntil?[NSString stringWithFormat:@"Resume · %@",Clock((NSInteger)ceil(self.pauseUntil.timeIntervalSinceNow))]:@"30s true color";
    [self.quickPauseButton setNeedsDisplay:YES];
    NSArray *workspaceIDs=[self.data.workspaces valueForKey:@"id"];
    NSArray *workspaceNames=[self.data.workspaces valueForKey:@"name"];
    if(![self.quickWorkspaceIDs isEqualToArray:workspaceIDs]||![self.quickWorkspaceChoice.itemTitles isEqualToArray:workspaceNames])[self populateQuickWorkspaces];
    NSInteger index=[self.quickWorkspaceChoice indexOfItemWithRepresentedObject:self.data.selectedID];
    if(index>=0&&self.quickWorkspaceChoice.indexOfSelectedItem!=index)[self.quickWorkspaceChoice selectItemAtIndex:index];
    self.quickWorkspaceChoice.enabled=!self.appLockActive;

    PaperSettings *settings=[PaperSettings new];[settings loadDictionary:self.profile[@"appearance"]];
    NSArray *values=@[@(settings.warmth),@(settings.matte),@(settings.grain),@(settings.dim)];
    for(NSUInteger i=0;i<self.quickSliders.count;i++){
        self.quickSliders[i].doubleValue=[values[i] doubleValue];
        self.quickValues[i].stringValue=[NSString stringWithFormat:@"%.0f%%",[values[i] doubleValue]*100];
    }
    NSInteger minutes=[self.profile[@"focusMinutes"] integerValue];
    NSInteger seconds=self.focusPhase?(NSInteger)ceil(self.focusEnd.timeIntervalSinceNow):minutes*60;
    NSInteger total=(self.focusPhase==2?[self.profile[@"breakMinutes"] integerValue]:minutes)*60;
    self.quickFocusClock.stringValue=Clock(seconds);
    self.quickFocusProgress.fraction=self.focusPhase?seconds/(CGFloat)MAX(1,total):0;
    BOOL cooling=self.cooldownUntil.timeIntervalSinceNow>0;
    self.quickFocusNote.stringValue=cooling?[NSString stringWithFormat:@"Cooldown · %@",Clock((NSInteger)ceil(self.cooldownUntil.timeIntervalSinceNow))]:
        self.focusPhase==2?@"Break in progress":self.focusPhase==1?([self.profile[@"strict"] boolValue]?@"Strict focus":@"Focus in progress"):
        [NSString stringWithFormat:@"%@ · %ldm break",[self.profile[@"strict"] boolValue]?@"Strict":@"Ready",(long)[self.profile[@"breakMinutes"] integerValue]];
    self.quickFocusButton.title=self.focusPhase>0?(self.focusPhase==2?@"End break":cooling?@"Please wait":@"End focus"):@"Start focus";
    self.quickFocusButton.symbol=self.focusPhase?@"stop.fill":@"play.fill";
    self.quickFocusButton.enabled=!cooling;
    [self.quickFocusButton setNeedsDisplay:YES];
    for(PaperButton *button in self.quickFocusPresets){button.state=button.tag==minutes;button.enabled=self.focusPhase==0;[button setNeedsDisplay:YES];}

    NSInteger appIndex=[self.quickAppChoice indexOfItemWithRepresentedObject:self.lockedApp];
    if(self.lockedApp&&appIndex<0){[self populateQuickApplications];appIndex=[self.quickAppChoice indexOfItemWithRepresentedObject:self.lockedApp];}
    if(appIndex>=0&&self.quickAppChoice.indexOfSelectedItem!=appIndex)[self.quickAppChoice selectItemAtIndex:appIndex];
    self.quickAppChoice.enabled=!self.appLockActive;
    NSInteger durationIndex=[self.quickLockDurationChoice indexOfItemWithRepresentedObject:@(self.guidedMinutes)];
    if(durationIndex<0){[self populateQuickLockDurations];durationIndex=[self.quickLockDurationChoice indexOfItemWithRepresentedObject:@(self.guidedMinutes)];}
    if(durationIndex>=0&&self.quickLockDurationChoice.indexOfSelectedItem!=durationIndex)[self.quickLockDurationChoice selectItemAtIndex:durationIndex];
    self.quickLockDurationChoice.hidden=self.appLockActive;
    self.quickLockStatus.stringValue=self.appLockActive?[NSString stringWithFormat:@"%@ remaining",Clock((NSInteger)ceil(self.appLockEnd.timeIntervalSinceNow))]:@"";
    self.quickLockButton.title=self.appLockActive?@"Unlock":@"Lock to app";
    self.quickLockButton.symbol=self.appLockActive?@"lock.open":@"lock";
    self.quickLockButton.enabled=self.lockedApp!=nil;
    [self.quickLockButton setNeedsDisplay:YES];
    for(PaperButton *button in self.quickThemeButtons){button.state=button.tag==PWGetInterfaceMode();[button setNeedsDisplay:YES];}
    self.updatingQuickUI=NO;
}
