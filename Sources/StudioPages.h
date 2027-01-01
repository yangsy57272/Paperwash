// Native studio layouts. The AppDelegate owns the models and actions used here.
- (void)buildStudio {
    if(self.rebuildingStudio)return;self.rebuildingStudio=YES;
    NSSize size=self.window.contentView.bounds.size;if(size.width<900||size.height<520)size=NSMakeSize(1240,790);
    self.lastLayoutSize=size;CGFloat w=size.width,h=size.height,rail=212,availableWidth=w-rail-60,contentWidth=MIN(1190,availableWidth),left=rail+30+(availableWidth-contentWidth)/2,right=left+contentWidth;
    self.root=[[NSView alloc]initWithFrame:NSMakeRect(0,0,w,h)];self.root.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;PWStyleSurface(self.root,PWCanvas(),0,nil);self.window.contentView=self.root;
    self.domainsField=nil;self.focusMinutesField=nil;self.breakMinutesField=nil;self.cooldownField=nil;self.scheduleStartField=nil;self.scheduleEndField=nil;self.guardStatus=nil;self.ruleProtectionStatus=nil;self.guardButton=nil;self.screenTimeOverview=nil;self.guidedDurationField=nil;self.limitUsageLabels=nil;self.limitStatusLabels=nil;self.limitProgressBars=nil;self.limitText=nil;self.displayStatus=nil;self.sessionStatus=nil;self.clockLabel=nil;self.focusNote=nil;self.focusDial=nil;self.browserStatus=nil;self.windDownStatus=nil;self.lockLabel=nil;self.focusButton=nil;self.appLockButton=nil;self.appLockChoose=nil;self.strictButton=nil;self.insightFocus=nil;self.insightSessions=nil;self.insightDistractions=nil;self.insightWeekly=nil;self.insightProgress=nil;self.weekChart=nil;self.usageList=nil;self.sliders=nil;self.values=nil;self.preview=nil;self.previewCaption=nil;self.toneButtons=nil;self.presetButtons=nil;self.grayscaleToggle=nil;self.deskClock=nil;self.deskDate=nil;self.deskSearch=nil;self.deskResultList=nil;self.deskReadingList=nil;self.deskProgress=nil;self.deskProgressText=nil;
    NSView *sidebar=Surface(self.root,NSMakeRect(0,0,rail,h),PWRail(),0,nil);sidebar.autoresizingMask=NSViewHeightSizable;
    NSImageView *mark=[[NSImageView alloc]initWithFrame:NSMakeRect(19,h-85,30,30)];mark.image=PWSymbol(@"square.on.square",25,PWGray(.94));[sidebar addSubview:mark];
    Editorial(sidebar,@"paperwash.",29,PWGray(.97),NSMakeRect(52,h-90,157,40));
    NSArray *names=@[@"Desk",@"Appearance",@"Focus",@"Screen Time",@"Automation",@"Activity"];
    NSArray *icons=@[@"square.grid.2x2",@"circle.lefthalf.filled",@"timer",@"hourglass",@"clock.arrow.circlepath",@"chart.bar.xaxis"];NSArray *tags=@[@(TabDesk),@(TabDisplay),@(TabFocus),@(TabScreenTime),@(TabAutomation),@(TabInsights)];
    AddLabel(sidebar,@"STUDIO",10,NSFontWeightSemibold,PWGray(.55),NSMakeRect(22,h-116,164,17));
    for(NSInteger i=0;i<6;i++){
        PaperButton *button=StyledButton(sidebar,names[i],icons[i],PWButtonNavigation,self,@selector(selectTab:),NSMakeRect(12,h-155-i*36,rail-24,34),NO);
        button.tag=[tags[i] integerValue];button.state=self.tab==button.tag;button.toolTip=[NSString stringWithFormat:@"%@  ⌘%ld",names[i],(long)i+1];
    }
    CGFloat groupY=h-366;DarkLine(sidebar,NSMakeRect(22,groupY+21,rail-44,1));AddLabel(sidebar,@"WORKSPACES",10,NSFontWeightSemibold,PWGray(.56),NSMakeRect(22,groupY-4,134,19));
    PaperButton *add=StyledButton(sidebar,@"",@"plus",PWButtonDarkQuiet,self,@selector(addWorkspace:),NSMakeRect(rail-46,groupY-9,29,27),NO);[add setAccessibilityLabel:@"New workspace"];add.toolTip=@"New workspace";
    CGFloat scrollY=83,scrollHeight=MAX(65,groupY-22-scrollY);NSScrollView *workspaceScroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(12,scrollY,rail-24,scrollHeight)];workspaceScroll.drawsBackground=NO;workspaceScroll.hasVerticalScroller=YES;workspaceScroll.scrollerStyle=NSScrollerStyleOverlay;workspaceScroll.autohidesScrollers=YES;
    CGFloat listHeight=MAX(scrollHeight,self.data.workspaces.count*35);NSView *list=[[NSView alloc]initWithFrame:NSMakeRect(0,0,rail-24,listHeight)];workspaceScroll.documentView=list;[sidebar addSubview:workspaceScroll];
    for(NSInteger i=0;i<(NSInteger)self.data.workspaces.count;i++){
        NSDictionary *profile=self.data.workspaces[i];WorkspaceButton *button=[[WorkspaceButton alloc]initWithFrame:NSMakeRect(0,listHeight-34-i*35,rail-24,32)];button.bordered=NO;button.buttonType=NSButtonTypeMomentaryPushIn;button.style=PWButtonWorkspace;button.title=profile[@"name"];button.symbol=profile[@"icon"]?:@"square.grid.2x2";button.target=self;button.action=@selector(selectWorkspace:);button.tag=i;button.state=[profile[@"id"] isEqualToString:self.data.selectedID];[list addSubview:button];
    }
    [workspaceScroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,listHeight-scrollHeight))];[workspaceScroll reflectScrolledClipView:workspaceScroll.contentView];
    DarkLine(sidebar,NSMakeRect(22,74,rail-44,1));
    NSView *dot=Surface(sidebar,NSMakeRect(23,54,6,6),PWGray(.74),3,nil);
    dot.autoresizingMask=NSViewNotSizable;
    self.sidebarStatus=AddLabel(sidebar,@"Ready",11,NSFontWeightMedium,PWGray(.72),NSMakeRect(36,48,rail-53,18));self.sidebarStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    PaperButton *desktop=StyledButton(sidebar,@"Back to desktop",@"rectangle.portrait.and.arrow.right",PWButtonDarkQuiet,self,@selector(hideStudio:),NSMakeRect(14,11,rail-28,31),NO);desktop.leading=YES;
    CGFloat commandWidth=186;
    NSTextField *crumb=AddLabel(self.root,self.profile[@"name"],13,NSFontWeightSemibold,PWMute(),NSMakeRect(left,h-57,MIN(164,contentWidth*.23),23));crumb.lineBreakMode=NSLineBreakByTruncatingTail;
    PaperButton *edit=StyledButton(self.root,@"Workspace settings",@"slider.horizontal.3",PWButtonQuiet,self,@selector(editWorkspace:),NSMakeRect(left+MIN(170,contentWidth*.23),h-63,164,33),NO);edit.toolTip=@"Edit, duplicate or remove this workspace";
    self.commandButton=StyledButton(self.root,@"Find anything   ⌘K",@"magnifyingglass",PWButtonOutline,self,@selector(openCommandPalette:),NSMakeRect(right-commandWidth,h-64,commandWidth,33),NO);self.commandButton.leading=YES;
    self.interfaceChoice=Choice(self.root,@[@"System",@"Light",@"Dark"],PWGetInterfaceMode(),self,@selector(interfaceChoiceChanged:),NSMakeRect(right-commandWidth-119,h-64,108,33));
    self.interfaceChoice.toolTip=@"Studio and menu bar appearance";[self.interfaceChoice setAccessibilityLabel:@"Interface appearance"];
    NSArray *pageTitles=@[@"Appearance",@"Focus",@"Screen time",@"Automation",@"Activity",@"Your desk"];NSString *titleText=pageTitles[MAX(0,MIN(5,self.tab))];
    Editorial(self.root,titleText,43,PWInk(),NSMakeRect(left-1,h-122,contentWidth-285,58));
    self.paperButton=StyledButton(self.root,@"Enable paper",@"circle.lefthalf.filled",PWButtonRegular,self,@selector(togglePaper:),NSMakeRect(right-135,h-113,135,38),YES);
    self.pauseButton=StyledButton(self.root,@"30s color",@"sun.max",PWButtonOutline,self,@selector(temporaryColor:),NSMakeRect(right-253,h-113,108,38),NO);
    self.displayStatus=AddLabel(self.root,@"",12,NSFontWeightMedium,PWMute(),NSMakeRect(left,h-145,MAX(240,contentWidth-275),21));self.displayStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    self.sessionStatus=AddLabel(self.root,@"",12,NSFontWeightMedium,PWInk(),NSMakeRect(right-270,h-143,270,20));self.sessionStatus.alignment=NSTextAlignmentRight;self.sessionStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    NSRect scrollFrame=NSMakeRect(left,18,contentWidth,MAX(300,h-177));
    self.studioScroll=[[NSScrollView alloc]initWithFrame:scrollFrame];self.studioScroll.drawsBackground=NO;self.studioScroll.borderType=NSNoBorder;self.studioScroll.hasVerticalScroller=YES;self.studioScroll.scrollerStyle=NSScrollerStyleOverlay;self.studioScroll.autohidesScrollers=YES;self.studioScroll.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;[self.root addSubview:self.studioScroll];
    CGFloat bodyWidth=NSWidth(self.studioScroll.contentView.bounds),viewport=NSHeight(self.studioScroll.contentView.bounds);
    CGFloat bodyHeight=MAX(600,MIN(740,viewport)),documentHeight=MAX(viewport,bodyHeight);
    NSView *document=[[NSView alloc]initWithFrame:NSMakeRect(0,0,bodyWidth,documentHeight)];NSView *body=[[NSView alloc]initWithFrame:NSMakeRect(0,documentHeight-bodyHeight,bodyWidth,bodyHeight)];[document addSubview:body];self.studioScroll.documentView=document;
    if(self.tab==TabDisplay)[self buildDisplay:body];else if(self.tab==TabFocus)[self buildFocus:body];else if(self.tab==TabScreenTime)[self buildScreenTime:body];else if(self.tab==TabAutomation)[self buildAutomation:body];else if(self.tab==TabInsights)[self buildInsights:body];else [self buildDesk:body];
    [self.studioScroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,documentHeight-viewport))];[self.studioScroll reflectScrolledClipView:self.studioScroll.contentView];
    self.rebuildingStudio=NO;[self updateLiveUI];
}
- (void)resizeStudio {
    if(self.rebuildingStudio||!self.root||self.window.attachedSheet)return;NSSize newSize=self.window.contentView.bounds.size;
    if(fabs(newSize.width-self.lastLayoutSize.width)<1&&fabs(newSize.height-self.lastLayoutSize.height)<1)return;
    NSString *domains=self.domainsField.string,*search=self.deskSearch.stringValue,*start=self.scheduleStartField.stringValue,*end=self.scheduleEndField.stringValue;
    NSArray *timing=self.focusMinutesField?@[self.focusMinutesField.stringValue,self.breakMinutesField.stringValue,self.cooldownField.stringValue]:nil;
    NSArray *goals=self.goalDayField?@[self.goalDayField.stringValue,self.goalWeekField.stringValue]:nil;
    NSString *guided=self.guidedDurationField.stringValue;[self buildStudio];
    if(domains&&self.domainsField)self.domainsField.string=domains;if(search&&self.deskSearch){self.deskSearch.stringValue=search;[self refreshDeskResults];}
    if(start&&self.scheduleStartField)self.scheduleStartField.stringValue=start;if(end&&self.scheduleEndField)self.scheduleEndField.stringValue=end;
    if(timing&&self.focusMinutesField){self.focusMinutesField.stringValue=timing[0];self.breakMinutesField.stringValue=timing[1];self.cooldownField.stringValue=timing[2];}
    if(goals&&self.goalDayField){self.goalDayField.stringValue=goals[0];self.goalWeekField.stringValue=goals[1];}if(guided&&self.guidedDurationField)self.guidedDurationField.stringValue=guided;
}
- (void)windowDidResize:(NSNotification *)notification {
    if(notification.object!=self.window||self.window.inLiveResize||self.rebuildingStudio||self.layoutScheduled)return;
    self.layoutScheduled=YES;dispatch_async(dispatch_get_main_queue(),^{self.layoutScheduled=NO;[self resizeStudio];});
}
- (void)windowDidEndLiveResize:(NSNotification *)notification {if(notification.object==self.window)[self resizeStudio];}
- (void)windowDidResignKey:(NSNotification *)notification {if(notification.object==self.commandPanel)[self.commandPanel orderOut:nil];}
- (void)openDesk:(id)sender {self.tab=TabDesk;[self buildStudio];[self showStudio:nil];}
- (void)openFocus:(id)sender {self.tab=TabFocus;[self buildStudio];[self showStudio:nil];}
- (void)selectTab:(id)sender {self.tab=[sender tag];[self buildStudio];[self showStudio:nil];}
- (void)updateDeskClock {
    if(!self.deskDate&&!self.deskClock)return;NSDateFormatter *clock=[NSDateFormatter new];clock.dateFormat=@"HH:mm";NSDateFormatter *day=[NSDateFormatter new];day.dateFormat=@"EEE, MMM d";
    self.deskClock.stringValue=self.demoMode?@"09:41":[clock stringFromDate:NSDate.date];self.deskDate.stringValue=self.demoMode?@"Mon, Dec 28 · 09:41":[NSString stringWithFormat:@"%@ · %@",[day stringFromDate:NSDate.date],[clock stringFromDate:NSDate.date]];
}
- (void)buildDesk:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),heroH=232,heroY=h-heroH;
    NSView *hero=Surface(body,NSMakeRect(0,heroY,w,heroH),PWGray(.125),17,nil);hero.layer.masksToBounds=YES;
    CGFloat imageX=w*.51;PWPhotoView *photo=[[PWPhotoView alloc]initWithFrame:NSMakeRect(imageX,0,w-imageX,heroH)];photo.photo=PWArt();[hero addSubview:photo];
    NSView *fade=[[NSView alloc]initWithFrame:NSMakeRect(imageX,0,MIN(98,w-imageX),heroH)];fade.wantsLayer=YES;CAGradientLayer *gradient=[CAGradientLayer layer];gradient.frame=fade.bounds;gradient.colors=@[(id)PWGray(.125).CGColor,(id)[PWGray(.125) colorWithAlphaComponent:0].CGColor];gradient.startPoint=CGPointMake(0,.5);gradient.endPoint=CGPointMake(1,.5);[fade.layer addSublayer:gradient];[hero addSubview:fade];
    AddLabel(hero,@"FOCUS SESSION",10,NSFontWeightSemibold,PWGray(.73),NSMakeRect(25,192,160,18));
    self.deskDate=AddLabel(hero,@"",11,NSFontWeightRegular,PWGray(.73),NSMakeRect(MAX(190,imageX-180),191,170,19));self.deskDate.alignment=NSTextAlignmentRight;
    self.clockLabel=AddLabel(hero,@"25:00",69,NSFontWeightLight,PWGray(.99),NSMakeRect(23,91,imageX-40,98));self.clockLabel.font=[NSFont monospacedDigitSystemFontOfSize:68 weight:NSFontWeightLight];
    self.focusNote=AddLabel(hero,@"Ready for focus",13,NSFontWeightRegular,PWGray(.78),NSMakeRect(27,70,imageX-38,22));
    self.focusButton=StyledButton(hero,@"Start focus",@"play.fill",PWButtonLight,self,@selector(toggleFocus:),NSMakeRect(25,20,148,39),YES);
    PaperButton *configure=StyledButton(hero,@"Session settings",@"slider.horizontal.3",PWButtonDarkQuiet,self,@selector(openFocus:),NSMakeRect(182,20,MIN(166,imageX-190),39),NO);configure.leading=YES;[self updateDeskClock];
    Section(body,@"Paper tools",NSMakeRect(0,heroY-42,w,25));
    NSArray *names=@[@"Library",@"Writer",@"Quiet browser",@"Sketchbook"],*symbols=@[@"book.closed",@"square.and.pencil",@"globe",@"pencil.tip"],*details=@[@"PDF, EPUB & notes",@"Markdown notebook",@"Read without noise",@"A blank page"];
    SEL actions[]={@selector(deskLibrary:),@selector(deskWriter:),@selector(deskBrowser:),@selector(deskSketch:)};CGFloat tileGap=10,tileW=(w-tileGap*3)/4,tileY=heroY-143;
    for(NSUInteger i=0;i<4;i++)TileButton(body,names[i],details[i],symbols[i],PWButtonTile,self,actions[i],NSMakeRect(i*(tileW+tileGap),tileY,tileW,94));
    CGFloat bottomH=tileY-17,leftW=floor(w*.54),rightW=w-leftW-14;
    NSView *launcher=Card(body,NSMakeRect(0,0,leftW,bottomH));Section(launcher,@"Launch",NSMakeRect(18,bottomH-40,leftW-122,24));
    StyledButton(launcher,@"Pin apps",@"pin",PWButtonQuiet,self,@selector(pinDeskApps:),NSMakeRect(leftW-133,bottomH-43,115,31),NO);
    self.deskSearch=[[NSSearchField alloc]initWithFrame:NSMakeRect(18,bottomH-79,leftW-36,32)];self.deskSearch.placeholderString=@"Search apps or documents";self.deskSearch.target=self;self.deskSearch.action=@selector(deskSearchChanged:);self.deskSearch.delegate=self;self.deskSearch.sendsSearchStringImmediately=YES;[launcher addSubview:self.deskSearch];
    NSScrollView *listScroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(14,10,leftW-28,MAX(35,bottomH-96))];listScroll.drawsBackground=NO;listScroll.hasVerticalScroller=YES;listScroll.autohidesScrollers=YES;listScroll.scrollerStyle=NSScrollerStyleOverlay;self.deskResultList=[[NSView alloc]initWithFrame:listScroll.contentView.bounds];listScroll.documentView=self.deskResultList;[launcher addSubview:listScroll];[self refreshDeskResults];
    NSView *reading=Card(body,NSMakeRect(leftW+14,0,rightW,bottomH));Section(reading,@"Continue reading",NSMakeRect(18,bottomH-40,rightW-125,24));
    StyledButton(reading,@"Library",nil,PWButtonQuiet,self,@selector(deskLibrary:),NSMakeRect(rightW-122,bottomH-43,104,31),NO).arrow=YES;
    self.deskReadingList=[[NSView alloc]initWithFrame:NSMakeRect(15,72,rightW-30,MAX(48,bottomH-115))];[reading addSubview:self.deskReadingList];
    RuleLine(reading,NSMakeRect(18,65,rightW-36,1));
    self.deskProgressText=AddLabel(reading,@"",12,NSFontWeightMedium,PWMute(),NSMakeRect(19,33,rightW-38,22));self.deskProgress=[[PWProgressView alloc]initWithFrame:NSMakeRect(20,20,rightW-40,4)];[reading addSubview:self.deskProgress];[self refreshDeskReading];
}
- (NSArray<NSDictionary *> *)searchApps:(NSString *)query {
    NSMutableArray *apps=[self.desk.pinnedApps mutableCopy]?:[NSMutableArray array];
    if(!self.demoMode){
        for(NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications)if(app.activationPolicy==NSApplicationActivationPolicyRegular&&app.bundleURL&&!PWAppListed(apps,app.bundleIdentifier)){NSDictionary *record=PWAppRecord(app.bundleURL);if(record)[apps addObject:record];}
        if(query.length)for(NSString *folder in @[@"/Applications",@"/System/Applications",@"/System/Applications/Utilities",[NSHomeDirectory() stringByAppendingPathComponent:@"Applications"]]){
            for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:folder error:nil])if([name.pathExtension isEqualToString:@"app"]&&[name localizedCaseInsensitiveContainsString:query]){NSDictionary *record=PWAppRecord([NSURL fileURLWithPath:[folder stringByAppendingPathComponent:name]]);if(record&&!PWAppListed(apps,record[@"id"]))[apps addObject:record];}
        }
    }
    return apps;
}
- (NSString *)launcherIcon:(NSDictionary *)record reading:(BOOL)reading {
    if(reading)return @"doc.text";NSString *identifier=[record[@"id"] lowercaseString];if([identifier containsString:@"chrome"]||[identifier containsString:@"safari"]||[identifier containsString:@"brave"]||[identifier containsString:@"edge"])return @"globe";
    if([identifier containsString:@"notes"])return @"note.text";if([identifier containsString:@"preview"])return @"doc.viewfinder";return @"app";
}
- (void)deskSearchChanged:(id)sender {[self refreshDeskResults];}
- (void)refreshDeskResults {
    if(!self.deskResultList)return;for(NSView *sub in [self.deskResultList.subviews copy])[sub removeFromSuperview];
    NSString *query=[self.deskSearch.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];NSArray *apps=[self searchApps:query];self.deskResults=[NSMutableArray array];
    for(NSDictionary *app in apps)if(!query.length||[app[@"name"] localizedCaseInsensitiveContainsString:query])[self.deskResults addObject:@{@"record":app,@"kind":@"app"}];
    for(NSDictionary *item in self.desk.library)if(query.length&&[item[@"title"] localizedCaseInsensitiveContainsString:query])[self.deskResults insertObject:@{@"record":item,@"kind":@"reading"} atIndex:0];
    NSUInteger count=MIN(query.length?40:MAX(6,self.desk.pinnedApps.count),self.deskResults.count);
    NSScrollView *scroll=self.deskResultList.enclosingScrollView;CGFloat width=NSWidth(scroll.contentView.bounds),height=MAX(NSHeight(scroll.contentView.bounds),count*32);[self.deskResultList setFrameSize:NSMakeSize(width,height)];
    if(!count)Wrap(self.deskResultList,query.length?@"No matching apps or documents.":@"Pin your favorite applications to start.",13,PWMute(),NSMakeRect(8,MAX(0,height-59),width-16,50));
    for(NSInteger i=0;i<(NSInteger)count;i++){NSDictionary *result=self.deskResults[i],*record=result[@"record"];BOOL reading=[result[@"kind"] isEqualToString:@"reading"];
        PaperButton *row=StyledButton(self.deskResultList,reading?record[@"title"]:record[@"name"],[self launcherIcon:record reading:reading],PWButtonQuiet,self,@selector(launchDeskResult:),NSMakeRect(0,height-31-i*32,width,30),NO);row.leading=YES;row.arrow=YES;row.tag=i;
    }
    [scroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,height-NSHeight(scroll.contentView.bounds)))];[scroll reflectScrolledClipView:scroll.contentView];
}
- (void)refreshDeskReading {
    if(!self.deskReadingList)return;for(NSView *sub in [self.deskReadingList.subviews copy])[sub removeFromSuperview];CGFloat w=NSWidth(self.deskReadingList.bounds),h=NSHeight(self.deskReadingList.bounds);
    NSArray *recent=[self.desk.library sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [(b[@"lastOpened"]?:@0) compare:(a[@"lastOpened"]?:@0)];}];
    if(!recent.count){
        PaperButton *import=StyledButton(self.deskReadingList,@"Import a document",@"plus.rectangle.on.rectangle",PWButtonOutline,self,@selector(deskImport:),NSMakeRect(2,MAX(2,h/2-21),w-4,42),NO);import.leading=YES;import.arrow=YES;
    }else{
        for(NSInteger i=0;i<(NSInteger)MIN(2,recent.count);i++){
            NSDictionary *item=recent[i];CGFloat rowH=MIN(49,h/2);if(recent.count==1)rowH=MIN(49,h);CGFloat y=h-rowH*(i+1);
            NSImageView *icon=[[NSImageView alloc]initWithFrame:NSMakeRect(3,y+6,28,30)];icon.image=PWSymbol(@"doc.text",21,PWMute());[self.deskReadingList addSubview:icon];
            NSTextField *name=AddLabel(self.deskReadingList,item[@"title"],13,NSFontWeightMedium,PWInk(),NSMakeRect(37,y+19,w-80,22));name.lineBreakMode=NSLineBreakByTruncatingTail;
            NSString *type=[item[@"type"] uppercaseString];NSString *position=[type isEqualToString:@"PDF"]?[NSString stringWithFormat:@"PDF · Page %ld",(long)[item[@"position"] integerValue]+1]:[type isEqualToString:@"EPUB"]?[NSString stringWithFormat:@"EPUB · Chapter %ld",(long)[item[@"position"] integerValue]+1]:type?:@"Text";
            SmallLabel(self.deskReadingList,position,NSMakeRect(38,y+1,w-75,18));
            PaperButton *resume=StyledButton(self.deskReadingList,@"",@"arrow.up.right",PWButtonQuiet,self,@selector(resumeDeskReading:),NSMakeRect(w-38,y+8,33,30),NO);resume.tag=[self.desk.library indexOfObjectIdenticalTo:item];[resume setAccessibilityLabel:[NSString stringWithFormat:@"Resume %@",item[@"title"]]];
        }
    }
    [self updateDeskProgress];
}
- (void)updateDeskProgress {
    if(!self.deskProgress)return;NSInteger seconds=[[self.data today][@"focus"] integerValue];NSInteger goal=MAX(1,self.data.dailyGoal);self.deskProgressText.stringValue=[NSString stringWithFormat:@"%@ focused today   /   %ldm goal",PWDurationString(seconds),(long)goal];self.deskProgress.fraction=(CGFloat)seconds/(goal*60.0);
}
- (void)resumeDeskReading:(NSButton *)sender{if(sender.tag>=0&&sender.tag<(NSInteger)self.desk.library.count)[self.desk openReader:self.desk.library[sender.tag]];}
- (void)deskImport:(id)sender{[self.desk importReading];}
- (void)pinDeskApps:(id)sender {[self pickApplications:YES title:@"Choose apps to pin to Desk" completion:^(NSArray *apps){[self.desk setPinnedApplications:apps];[self refreshDeskResults];}];}
- (void)launchDeskRecord:(NSDictionary *)result {
    NSDictionary *record=result[@"record"];if([result[@"kind"] isEqualToString:@"reading"]){[self.desk openReader:record];return;}
    if([self shouldBlock:record[@"id"]]){[self showNotice:@"This app is restricted" detail:[self restrictionForIdentifier:record[@"id"]][@"reason"]];return;}
    NSURL *url=record[@"path"]?[NSURL fileURLWithPath:record[@"path"]]:[NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:record[@"id"]];if(url)[NSWorkspace.sharedWorkspace openApplicationAtURL:url configuration:[NSWorkspaceOpenConfiguration configuration] completionHandler:nil];
}
- (void)launchDeskResult:(NSButton *)sender {if(sender.tag>=0&&sender.tag<(NSInteger)self.deskResults.count)[self launchDeskRecord:self.deskResults[sender.tag]];}
- (void)deskLibrary:(id)sender{[self.desk openLibrary];}
- (void)deskWriter:(id)sender{[self.desk openWriter];}
- (void)deskBrowser:(id)sender{[self.desk openBrowser];}
- (void)deskSketch:(id)sender{[self.desk openSketch];}

- (void)buildDisplay:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),modeH=67,modeY=h-modeH-28;
    Section(body,@"Display mode",NSMakeRect(0,h-25,w,22));
    NSArray *names=PWToneNames(),*symbols=@[@"doc.text",@"circle.lefthalf.filled",@"sun.horizon",@"sunset",@"moon.stars",@"flame"],*details=@[@"Paper tones",@"Original",@"Soft warm",@"Evening",@"Deep warm",@"Low light"];
    CGFloat modeW=(w-5*8)/6;NSMutableArray *modes=[NSMutableArray array];
    for(NSInteger i=0;i<6;i++){PaperButton *button=TileButton(body,names[i],details[i],symbols[i],PWButtonMode,self,@selector(toneButtonChanged:),NSMakeRect(i*(modeW+8),modeY,modeW,modeH));button.tag=i;[modes addObject:button];}self.toneButtons=modes;
    CGFloat panelH=modeY-16,leftW=floor(w*.54),rightW=w-leftW-16;
    NSView *sample=Card(body,NSMakeRect(0,0,leftW,panelH));Editorial(sample,@"On paper",27,PWInk(),NSMakeRect(20,panelH-51,leftW-40,37));
    self.previewCaption=SmallLabel(sample,@"Filter preview",NSMakeRect(22,panelH-70,leftW-44,18));
    self.preview=[[PreviewView alloc]initWithFrame:NSMakeRect(17,101,leftW-34,panelH-181)];[sample addSubview:self.preview];
    Section(sample,@"Paper finish",NSMakeRect(20,66,leftW-40,24));
    NSArray *finishes=@[@"Cotton",@"Graphite",@"Ivory"];NSMutableArray *buttons=[NSMutableArray array];CGFloat finishW=(leftW-40-16)/3;
    for(NSInteger i=0;i<3;i++){PaperButton *button=StyledButton(sample,finishes[i],nil,PWButtonFinish,self,@selector(presetChanged:),NSMakeRect(20+i*(finishW+8),20,finishW,39),NO);button.tag=i;[buttons addObject:button];}self.presetButtons=buttons;
    NSView *controls=Card(body,NSMakeRect(leftW+16,0,rightW,panelH));Section(controls,@"Fine tune",NSMakeRect(19,panelH-44,rightW-115,26));StyledButton(controls,@"Reset",@"arrow.counterclockwise",PWButtonQuiet,self,@selector(resetAppearance:),NSMakeRect(rightW-106,panelH-47,87,29),NO);
    self.grayscaleToggle=Toggle(controls,@"Grayscale",[self editSettings].desaturate>=.5,self,@selector(grayscaleChanged:),NSMakeRect(20,panelH-82,rightW-40,32));
    RuleLine(controls,NSMakeRect(20,panelH-88,rightW-40,1));
    self.sliders=[NSMutableArray array];self.values=[NSMutableArray array];NSArray *labels=@[@"Warmth",@"Matte softness",@"Paper grain",@"Dimming"];
    for(NSInteger i=0;i<4;i++){CGFloat y=panelH-136-i*50;
        AddLabel(controls,labels[i],13,NSFontWeightMedium,PWInk(),NSMakeRect(20,y+22,rightW-110,21));
        NSTextField *value=AddLabel(controls,@"",12,NSFontWeightMedium,PWMute(),NSMakeRect(rightW-75,y+22,55,21));value.alignment=NSTextAlignmentRight;
        NSSlider *slider=[[NSSlider alloc]initWithFrame:NSMakeRect(20,y,rightW-40,23)];slider.cell=[MonoSliderCell new];slider.minValue=0;slider.maxValue=1;slider.continuous=YES;slider.target=self;slider.action=@selector(sliderChanged:);slider.tag=i+1;[slider setAccessibilityLabel:labels[i]];[controls addSubview:slider];[self.sliders addObject:slider];[self.values addObject:value];
    }
    CGFloat routingY=panelH-300;RuleLine(controls,NSMakeRect(20,routingY,rightW-40,1));
    SmallLabel(controls,@"Display",NSMakeRect(20,routingY-26,90,18));NSMutableArray *displayNames=[NSMutableArray arrayWithObject:@"All displays"];NSMutableArray *keys=[NSMutableArray arrayWithObject:@""];
    for(NSScreen *screen in NSScreen.screens){[displayNames addObject:screen.localizedName?:@"Display"];[keys addObject:ScreenKey(screen)];}
    NSInteger selected=self.monitorKey?[keys indexOfObject:self.monitorKey]:0;if(selected==NSNotFound){self.monitorKey=nil;selected=0;}
    self.displayChoice=Choice(controls,displayNames,selected,self,@selector(monitorChanged:),NSMakeRect(111,routingY-34,rightW-131,29));
    self.monitorToggle=Toggle(controls,self.monitorKey?@"Custom tones on this display":@"Share tones across displays",self.monitorKey&&self.profile[@"monitors"][self.monitorKey]!=nil,self,@selector(monitorOverrideChanged:),NSMakeRect(20,routingY-66,rightW-40,29));self.monitorToggle.enabled=self.monitorKey!=nil;
    CGFloat buttonW=(rightW-48)/2;StyledButton(controls,@"Daily tones",@"sun.horizon",PWButtonOutline,self,@selector(configureToneSchedule:),NSMakeRect(20,18,buttonW,35),NO);
    StyledButton(controls,@"Advanced",@"slider.horizontal.3",PWButtonOutline,self,@selector(configureDisplayExtras:),NSMakeRect(28+buttonW,18,buttonW,35),NO);
    [self updateAppearanceControls];
}
- (void)grayscaleChanged:(NSButton *)sender {
    PaperSettings *settings=[self editSettings];settings.desaturate=sender.state==NSControlStateValueOn?1:0;settings.preset=-1;[self storeAppearance:settings];
}

- (void)buildFocus:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),lockH=110,upperH=h-lockH-15,leftW=floor(w*.42),rightW=w-leftW-15;
    NSView *session=Card(body,NSMakeRect(0,lockH+15,leftW,upperH));Editorial(session,@"Focus session",27,PWInk(),NSMakeRect(19,upperH-48,leftW-38,34));
    CGFloat dialSize=MIN(218,MIN(leftW-68,upperH-206)),dialX=(leftW-dialSize)/2,dialY=upperH-dialSize-57;
    self.focusDial=[[FocusDial alloc]initWithFrame:NSMakeRect(dialX,dialY,dialSize,dialSize)];self.focusDial.fraction=1;[session addSubview:self.focusDial];
    self.clockLabel=AddLabel(session,@"25:00",48,NSFontWeightLight,PWInk(),NSMakeRect(dialX+6,dialY+dialSize/2-28,dialSize-12,65));self.clockLabel.font=[NSFont monospacedDigitSystemFontOfSize:MIN(47,dialSize*.235) weight:NSFontWeightLight];self.clockLabel.alignment=NSTextAlignmentCenter;
    self.focusNote=AddLabel(session,@"Ready for focus",11,NSFontWeightMedium,PWMute(),NSMakeRect(16,dialY-29,leftW-32,21));self.focusNote.alignment=NSTextAlignmentCenter;
    CGFloat fieldsY=119,fieldW=(leftW-51)/2;SmallLabel(session,@"WORK · MIN",NSMakeRect(20,fieldsY+34,fieldW,16));SmallLabel(session,@"BREAK · MIN",NSMakeRect(31+fieldW,fieldsY+34,fieldW,16));
    self.focusMinutesField=Input(session,[self.profile[@"focusMinutes"] stringValue],NSMakeRect(20,fieldsY,fieldW,29));self.breakMinutesField=Input(session,[self.profile[@"breakMinutes"] stringValue],NSMakeRect(31+fieldW,fieldsY,fieldW,29));self.focusMinutesField.alignment=NSTextAlignmentCenter;self.breakMinutesField.alignment=NSTextAlignmentCenter;
    self.strictButton=Toggle(session,@"Strict cooldown",[self.profile[@"strict"] boolValue],self,@selector(strictChanged:),NSMakeRect(20,77,leftW-126,30));
    self.cooldownField=Input(session,[self.profile[@"cooldown"] stringValue],NSMakeRect(leftW-94,77,53,29));self.cooldownField.alignment=NSTextAlignmentCenter;SmallLabel(session,@"s",NSMakeRect(leftW-33,83,18,20));
    for(NSTextField *field in @[self.focusMinutesField,self.breakMinutesField,self.cooldownField]){field.target=self;field.action=@selector(focusTimingChanged:);[(NSTextFieldCell *)field.cell setSendsActionOnEndEditing:YES];}
    self.focusButton=StyledButton(session,@"Start focus",@"play.fill",PWButtonRegular,self,@selector(toggleFocus:),NSMakeRect(20,20,leftW-40,41),YES);
    NSView *rules=Card(body,NSMakeRect(leftW+15,lockH+15,rightW,upperH));Section(rules,@"Application rules",NSMakeRect(20,upperH-40,rightW-40,25));
    CGFloat selectW=MIN(rightW-176,rightW*.62);self.appModeChoice=Choice(rules,@[@"No app restrictions",@"Block selected apps",@"Allow only selected apps"],[self.profile[@"appMode"] integerValue],self,@selector(appModeChanged:),NSMakeRect(20,upperH-80,selectW,32));
    StyledButton(rules,@"Choose apps",@"plus",PWButtonOutline,self,@selector(chooseRuleApps:),NSMakeRect(28+selectW,upperH-79,rightW-48-selectW,31),NO);
    Wrap(rules,PWAppNames(self.profile[@"apps"]),12,PWMute(),NSMakeRect(21,upperH-129,rightW-42,43));
    Toggle(rules,@"Apply rules outside focus sessions",[self.profile[@"alwaysRules"] boolValue],self,@selector(alwaysRulesChanged:),NSMakeRect(20,upperH-166,rightW-40,32));
    CGFloat divider=upperH-178;RuleLine(rules,NSMakeRect(20,divider,rightW-40,1));
    Section(rules,@"Website rules",NSMakeRect(20,divider-40,rightW-190,25));self.browserStatus=SmallLabel(rules,@"",NSMakeRect(rightW-175,divider-37,155,20));self.browserStatus.alignment=NSTextAlignmentRight;
    self.webModeChoice=Choice(rules,@[@"No website restrictions",@"Block listed domains",@"Allow only listed domains"],[self.profile[@"webMode"] integerValue],self,@selector(webModeChanged:),NSMakeRect(20,divider-78,rightW-40,32));
    CGFloat scrollY=79,scrollH=MAX(45,divider-86-scrollY);NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(20,scrollY,rightW-40,scrollH)];scroll.borderType=NSBezelBorder;scroll.hasVerticalScroller=YES;self.domainsField=[[NSTextView alloc]initWithFrame:scroll.contentView.bounds];self.domainsField.font=[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];self.domainsField.textContainerInset=NSMakeSize(6,5);self.domainsField.string=[self.profile[@"domains"] componentsJoinedByString:@"\n"];scroll.documentView=self.domainsField;[rules addSubview:scroll];
    SmallLabel(rules,@"One domain per line · local HTML stays available",NSMakeRect(20,53,rightW-40,20));
    CGFloat saveW=(rightW-48)/2;StyledButton(rules,@"Save domains",nil,PWButtonRegular,self,@selector(saveDomains:),NSMakeRect(20,17,saveW,31),NO);
    StyledButton(rules,@"Connect browsers",@"globe",PWButtonOutline,self,@selector(connectChrome:),NSMakeRect(28+saveW,17,saveW,31),NO);
    NSView *lock=Surface(body,NSMakeRect(0,0,w,lockH),PWSoft(),14,nil);NSImageView *icon=[[NSImageView alloc]initWithFrame:NSMakeRect(21,lockH-49,31,31)];icon.image=PWSymbol(@"lock.circle",27,PWInk());[lock addSubview:icon];
    Section(lock,@"Guided App Lock",NSMakeRect(61,lockH-47,MAX(200,w*.40),25));self.lockLabel=AddLabel(lock,@"",13,NSFontWeightMedium,PWMute(),NSMakeRect(62,lockH-72,MAX(190,w*.40-15),24));self.lockLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    self.limitText=SmallLabel(lock,@"",NSMakeRect(62,13,MAX(220,w*.45),18));self.limitText.lineBreakMode=NSLineBreakByTruncatingTail;
    CGFloat actionW=MIN(142,(w*.48-16)/3),x=w-20-actionW*3-16;
    self.appLockChoose=StyledButton(lock,@"Choose app",nil,PWButtonOutline,self,@selector(chooseLockApp:),NSMakeRect(x,36,actionW,37),NO);
    self.appLockButton=StyledButton(lock,@"Lock to app",@"lock",PWButtonRegular,self,@selector(toggleAppLock:),NSMakeRect(x+actionW+8,36,actionW,37),YES);
    StyledButton(lock,@"Manage limits",nil,PWButtonQuiet,self,@selector(manageLimits:),NSMakeRect(x+2*(actionW+8),36,actionW,37),NO).arrow=YES;
}

- (void)openScreenTime:(id)sender {self.tab=TabScreenTime;[self buildStudio];[self showStudio:nil];}
- (void)buildScreenTime:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),rightW=MIN(318,MAX(260,w*.32)),leftW=w-rightW-15;
    NSView *limits=Card(body,NSMakeRect(0,0,leftW,h));
    Section(limits,self.showSiteLimits?@"Website limits":@"Application limits",NSMakeRect(20,h-44,leftW-186,25));
    self.screenTimeOverview=SmallLabel(limits,@"",NSMakeRect(20,h-68,leftW-40,20));
    StyledButton(limits,self.showSiteLimits?@"Add website":@"Add app",@"plus",PWButtonRegular,self,self.showSiteLimits?@selector(addWebsiteLimit:):@selector(addScreenTimeLimit:),NSMakeRect(leftW-149,h-47,129,35),YES);
    PaperButton *appsTab=StyledButton(limits,@"Applications",@"app",PWButtonOutline,self,@selector(showAppLimits:),NSMakeRect(20,h-109,139,32),NO);appsTab.state=!self.showSiteLimits;
    PaperButton *sitesTab=StyledButton(limits,@"Websites",@"globe",PWButtonOutline,self,@selector(showWebsiteLimits:),NSMakeRect(167,h-109,130,32),NO);sitesTab.state=self.showSiteLimits;
    RuleLine(limits,NSMakeRect(20,h-126,leftW-40,1));
    SmallLabel(limits,self.showSiteLimits?@"DOMAIN":@"APPLICATION",NSMakeRect(20,h-151,leftW*.4,19));
    SmallLabel(limits,@"TODAY / LIMIT",NSMakeRect(leftW*.54,h-151,140,19));
    self.limitUsageLabels=[NSMutableDictionary dictionary];self.limitStatusLabels=[NSMutableDictionary dictionary];self.limitProgressBars=[NSMutableDictionary dictionary];
    CGFloat listHeight=h-204;NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(16,44,leftW-32,listHeight)];scroll.drawsBackground=NO;scroll.hasVerticalScroller=YES;scroll.scrollerStyle=NSScrollerStyleOverlay;scroll.autohidesScrollers=YES;
    NSArray *records=self.showSiteLimits?self.data.siteLimits:self.data.limits;CGFloat width=leftW-32,height=MAX(listHeight,records.count*86);NSView *list=[[NSView alloc]initWithFrame:NSMakeRect(0,0,width,height)];scroll.documentView=list;[limits addSubview:scroll];
    if(!records.count){
        NSImageView *empty=[[NSImageView alloc]initWithFrame:NSMakeRect(width/2-28,height*.57,56,56)];empty.image=PWSymbol(self.showSiteLimits?@"globe":@"hourglass",42,PWGray(.58));[list addSubview:empty];
        NSTextField *title=Editorial(list,self.showSiteLimits?@"No website limits":@"No app limits",27,PWInk(),NSMakeRect(12,height*.57-48,width-24,37));title.alignment=NSTextAlignmentCenter;
        NSTextField *message=Wrap(list,self.showSiteLimits?@"Create a daily allowance or schedule for a domain.":@"Give distracting apps a daily allowance or blocked hours.",13,PWMute(),NSMakeRect(width*.13,height*.57-91,width*.74,42));message.alignment=NSTextAlignmentCenter;
    }
    for(NSUInteger i=0;i<records.count;i++){
        NSDictionary *rule=records[i];NSString *identifier=self.showSiteLimits?rule[@"domain"]:rule[@"id"];CGFloat y=height-86*(i+1)+2;CGFloat usageX=width*.53,buttonX=width-124,usageW=MAX(70,buttonX-usageX-9);
        NSView *tile=Surface(list,NSMakeRect(5,y+24,42,42),PWSoft(),9,nil);NSImageView *glyph=[[NSImageView alloc]initWithFrame:NSMakeRect(9,9,24,24)];glyph.image=PWSymbol(self.showSiteLimits?@"globe":@"app",21,PWInk());[tile addSubview:glyph];
        NSTextField *name=AddLabel(list,self.showSiteLimits?rule[@"domain"]:rule[@"name"],14,NSFontWeightSemibold,PWInk(),NSMakeRect(58,y+46,MAX(90,usageX-66),22));name.lineBreakMode=NSLineBreakByTruncatingTail;
        NSTextField *status=SmallLabel(list,@"",NSMakeRect(58,y+16,MAX(110,usageX-66),22));status.lineBreakMode=NSLineBreakByTruncatingTail;self.limitStatusLabels[identifier]=status;
        NSTextField *usage=AddLabel(list,@"",12,NSFontWeightMedium,PWInk(),NSMakeRect(usageX,y+44,usageW,22));usage.lineBreakMode=NSLineBreakByTruncatingTail;self.limitUsageLabels[identifier]=usage;PWProgressView *progress=[[PWProgressView alloc]initWithFrame:NSMakeRect(usageX,y+35,usageW,4)];[list addSubview:progress];self.limitProgressBars[identifier]=progress;
        PaperButton *edit=StyledButton(list,@"Edit",nil,PWButtonOutline,self,self.showSiteLimits?@selector(editWebsiteRow:):@selector(editScreenTimeRow:),NSMakeRect(buttonX,y+42,114,29),NO);edit.tag=i;
        PaperButton *pause=StyledButton(list,self.showSiteLimits?@"5 min…":[rule[@"temporaryUntil"] doubleValue]>NSDate.date.timeIntervalSince1970?@"Resume…":@"Pause…",nil,PWButtonQuiet,self,self.showSiteLimits?@selector(websiteGraceRow:):@selector(pauseScreenTimeRow:),NSMakeRect(buttonX,y+8,114,29),NO);pause.tag=i;
        RuleLine(list,NSMakeRect(7,y,width-14,1));
    }
    [scroll.contentView scrollToPoint:NSMakePoint(0,MAX(0,height-listHeight))];[scroll reflectScrolledClipView:scroll.contentView];
    SmallLabel(limits,self.showSiteLimits?@"Budgets count time in the foreground browser.":@"Daily allowances reset at midnight.",NSMakeRect(20,15,leftW-40,21));
    CGFloat protectionH=floor(h*.46),guidedH=h-protectionH-14;
    NSView *protection=Card(body,NSMakeRect(leftW+15,h-protectionH,rightW,protectionH));
    Section(protection,@"Protection",NSMakeRect(18,protectionH-42,rightW-36,27));
    NSImageView *shield=[[NSImageView alloc]initWithFrame:NSMakeRect(18,protectionH-83,25,25)];shield.image=PWSymbol(@"shield.lefthalf.filled",20,PWInk());[protection addSubview:shield];
    self.guardStatus=AddLabel(protection,@"",12,NSFontWeightMedium,PWInk(),NSMakeRect(51,protectionH-80,rightW-68,23));self.guardStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    Wrap(protection,@"Accessibility can intercept input before the restriction shield appears.",12,PWMute(),NSMakeRect(18,protectionH-138,rightW-36,47));
    self.guardButton=StyledButton(protection,@"Enable enhanced protection…",nil,PWButtonOutline,self,@selector(configureEnhancedProtection:),NSMakeRect(18,protectionH-173,rightW-36,32),NO);
    RuleLine(protection,NSMakeRect(18,75,rightW-36,1));
    self.ruleProtectionStatus=SmallLabel(protection,@"",NSMakeRect(18,48,rightW-36,23));self.ruleProtectionStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    StyledButton(protection,@"Passcode & rules",@"lock",PWButtonRegular,self,@selector(configureRuleProtection:),NSMakeRect(18,12,rightW-36,32),NO);
    NSView *guided=Card(body,NSMakeRect(leftW+15,0,rightW,guidedH));Section(guided,@"Guided App Lock",NSMakeRect(18,guidedH-43,rightW-36,28));
    Wrap(guided,@"Restrict access to a single selected application.",12,PWMute(),NSMakeRect(18,guidedH-86,rightW-36,40));
    SmallLabel(guided,@"Duration · minutes",NSMakeRect(18,guidedH-122,rightW-117,21));self.guidedDurationField=Input(guided,[@(self.guidedMinutes) stringValue],NSMakeRect(rightW-96,guidedH-126,76,30));self.guidedDurationField.alignment=NSTextAlignmentCenter;
    StyledButton(guided,@"Save duration",nil,PWButtonOutline,self,@selector(saveGuidedDuration:),NSMakeRect(18,guidedH-166,rightW-36,31),NO);
    RuleLine(guided,NSMakeRect(18,96,rightW-36,1));
    StyledButton(guided,@"Preview a shield",@"lock.rectangle",PWButtonRegular,self,@selector(previewRestrictionShield:),NSMakeRect(18,53,rightW-36,33),YES);
    StyledButton(guided,@"macOS Screen Time",@"arrow.up.right",PWButtonQuiet,self,@selector(openSystemScreenTime:),NSMakeRect(18,14,rightW-36,32),NO);
    [self updateScreenTimeRows];
}

- (void)buildAutomation:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),leftW=floor(w*.49),rightW=w-leftW-15;
    NSView *workspace=Card(body,NSMakeRect(0,0,leftW,h));Editorial(workspace,@"Workspace routine",27,PWInk(),NSMakeRect(20,h-53,leftW-40,37));
    Section(workspace,@"Daily workspace",NSMakeRect(20,h-93,leftW-40,24));
    Wrap(workspace,@"Activate this workspace automatically during selected hours.",13,PWMute(),NSMakeRect(20,h-135,leftW-40,37));
    CGFloat fieldW=(leftW-50)/2;SmallLabel(workspace,@"START",NSMakeRect(20,h-169,fieldW,18));SmallLabel(workspace,@"END",NSMakeRect(30+fieldW,h-169,fieldW,18));
    self.scheduleStartField=Input(workspace,self.profile[@"scheduleStart"],NSMakeRect(20,h-202,fieldW,32));self.scheduleEndField=Input(workspace,self.profile[@"scheduleEnd"],NSMakeRect(30+fieldW,h-202,fieldW,32));self.scheduleStartField.alignment=NSTextAlignmentCenter;self.scheduleEndField.alignment=NSTextAlignmentCenter;
    Toggle(workspace,@"Enable daily schedule",[self.profile[@"scheduleEnabled"] boolValue],self,@selector(scheduleEnabledChanged:),NSMakeRect(20,h-242,leftW-40,32));
    StyledButton(workspace,@"Save schedule",nil,PWButtonRegular,self,@selector(saveSchedule:),NSMakeRect(20,h-287,leftW-40,34),YES);
    RuleLine(workspace,NSMakeRect(20,h-309,leftW-40,1));
    Section(workspace,@"Per-app switching",NSMakeRect(20,h-350,leftW-40,26));Wrap(workspace,@"Bring an assigned application forward to activate this workspace.",13,PWMute(),NSMakeRect(20,h-398,leftW-40,43));
    Wrap(workspace,PWAppNames(self.profile[@"autoApps"]),13,PWInk(),NSMakeRect(20,87,leftW-40,MAX(42,h-498)));
    StyledButton(workspace,@"Assign applications",@"plus",PWButtonOutline,self,@selector(chooseAutoApps:),NSMakeRect(20,25,leftW-40,39),NO);
    NSView *routine=Card(body,NSMakeRect(leftW+15,0,rightW,h));Editorial(routine,@"Light & downtime",27,PWInk(),NSMakeRect(20,h-53,rightW-40,37));
    Section(routine,@"Daily tones",NSMakeRect(20,h-91,rightW-130,24));StyledButton(routine,@"Schedule",@"clock",PWButtonQuiet,self,@selector(configureToneSchedule:),NSMakeRect(rightW-138,h-95,120,31),NO);
    NSDictionary *schedule=self.data.toneSchedule;BOOL enabled=[schedule[@"enabled"] boolValue];CGFloat bandW=rightW-40;
    NSString *periods[3]={@"day",@"evening",@"night"};
    for(NSInteger i=0;i<3;i++){CGFloat col=bandW/3,x=20+col*i;NSString *key=periods[i];NSView *sample=Surface(routine,NSMakeRect(x,h-147,col-5,10),PWGray(.83-i*.28),4,nil);sample.autoresizingMask=NSViewNotSizable;
        SmallLabel(routine,schedule[key]?:@"",NSMakeRect(x,h-172,col-5,20));AddLabel(routine,PWToneName(schedule[[key stringByAppendingString:@"Mode"]]),12,NSFontWeightMedium,PWInk(),NSMakeRect(x,h-195,col-5,20));}
    SmallLabel(routine,enabled?@"Daily tone schedule enabled":@"Daily tone schedule off",NSMakeRect(20,h-218,rightW-40,19));
    Toggle(routine,@"Adaptive evening appearance",[self.profile[@"adaptive"] boolValue],self,@selector(adaptiveChanged:),NSMakeRect(20,h-253,rightW-40,31));
    RuleLine(routine,NSMakeRect(20,h-268,rightW-40,1));
    Section(routine,@"Evening wind-down",NSMakeRect(20,h-307,rightW-40,26));
    self.windDownStatus=SmallLabel(routine,@"",NSMakeRect(20,h-336,rightW-40,22));self.windDownStatus.lineBreakMode=NSLineBreakByTruncatingTail;
    StyledButton(routine,@"Configure wind-down",@"moon",PWButtonOutline,self,@selector(configureWindDown:),NSMakeRect(20,h-376,rightW-40,33),NO);
    RuleLine(routine,NSMakeRect(20,h-394,rightW-40,1));
    Section(routine,@"Continuity",NSMakeRect(20,h-434,rightW-40,25));
    Toggle(routine,@"Resume workspace at launch",self.resumeOnLaunch,self,@selector(resumeChanged:),NSMakeRect(20,h-473,rightW-40,32));
    Toggle(routine,@"Keep tones when Mac locks",self.keepLocked,self,@selector(keepLockedChanged:),NSMakeRect(20,h-513,rightW-40,32));
    Wrap(routine,@"Native display tones may be limited on the secure lock screen.",12,PWMute(),NSMakeRect(20,19,rightW-40,43));
}

- (void)buildInsights:(NSView *)body {
    CGFloat w=NSWidth(body.bounds),h=NSHeight(body.bounds),statH=122,goalH=112,chartH=h-statH-goalH-30,leftW=floor(w*.56),rightW=w-leftW-15;
    NSView *stats=Surface(body,NSMakeRect(0,h-statH,w,statH),PWRail(),15,nil);NSArray *titles=@[@"Focus today",@"Sessions completed",@"Distractions blocked"];
    for(NSInteger i=0;i<3;i++){CGFloat col=w/3,x=22+i*col;
        AddLabel(stats,titles[i],12,NSFontWeightMedium,PWGray(.72),NSMakeRect(x,statH-35,col-42,21));
        NSTextField *stat=AddLabel(stats,@"—",42,NSFontWeightLight,PWGray(.99),NSMakeRect(x,22,col-42,62));stat.font=[NSFont monospacedDigitSystemFontOfSize:41 weight:NSFontWeightLight];
        if(i==0)self.insightFocus=stat;else if(i==1)self.insightSessions=stat;else self.insightDistractions=stat;
        if(i<2)DarkLine(stats,NSMakeRect((i+1)*col,19,1,statH-38));
    }
    self.insightProgress=[[PWProgressView alloc]initWithFrame:NSMakeRect(22,14,w/3-44,3)];self.insightProgress.dark=YES;[stats addSubview:self.insightProgress];
    NSView *week=Card(body,NSMakeRect(0,goalH+15,leftW,chartH));Section(week,@"Focus this week",NSMakeRect(20,chartH-41,leftW-40,26));self.insightWeekly=SmallLabel(week,@"",NSMakeRect(20,chartH-65,leftW-40,20));
    self.weekChart=[[WeekChart alloc]initWithFrame:NSMakeRect(20,19,leftW-40,chartH-104)];[week addSubview:self.weekChart];
    NSView *usage=Card(body,NSMakeRect(leftW+15,goalH+15,rightW,chartH));Section(usage,@"Today's app activity",NSMakeRect(18,chartH-41,rightW-36,26));
    self.usageList=[[NSView alloc]initWithFrame:NSMakeRect(18,17,rightW-36,chartH-71)];[usage addSubview:self.usageList];
    NSView *goals=Card(body,NSMakeRect(0,0,w,goalH));Section(goals,@"Study goals",NSMakeRect(20,goalH-37,w-40,23));
    SmallLabel(goals,@"Daily minutes",NSMakeRect(20,48,109,20));SmallLabel(goals,@"Weekly minutes",NSMakeRect(135,48,114,20));
    self.goalDayField=Input(goals,[@(self.data.dailyGoal) stringValue],NSMakeRect(20,14,105,30));self.goalWeekField=Input(goals,[@(self.data.weeklyGoal) stringValue],NSMakeRect(135,14,109,30));
    StyledButton(goals,@"Save",nil,PWButtonRegular,self,@selector(saveGoals:),NSMakeRect(255,14,74,30),YES);
    Toggle(goals,@"Track local activity",self.data.tracking,self,@selector(trackingChanged:),NSMakeRect(347,14,177,31));
    StyledButton(goals,@"Clear history",nil,PWButtonQuiet,self,@selector(clearActivity:),NSMakeRect(w-140,14,120,30),NO);
    [self updateInsights];
}

- (void)openCommandPalette:(id)sender {
    if(self.commandPanel.visible){[self.commandPanel orderOut:nil];return;}
    [self showStudio:nil];
    if(!self.commandPanel){
        self.commandPanel=[[NSPanel alloc]initWithContentRect:NSMakeRect(0,0,548,390) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
        self.commandPanel.title=@"Go to…";self.commandPanel.titleVisibility=NSWindowTitleHidden;self.commandPanel.titlebarAppearsTransparent=YES;self.commandPanel.releasedWhenClosed=NO;self.commandPanel.level=NSFloatingWindowLevel;self.commandPanel.hidesOnDeactivate=YES;self.commandPanel.delegate=self;
        NSView *root=self.commandPanel.contentView;PWStyleSurface(root,PWCanvas(),0,nil);
        self.commandSearch=[[NSSearchField alloc]initWithFrame:NSMakeRect(20,330,508,36)];self.commandSearch.placeholderString=@"Find actions, workspaces, apps or documents";self.commandSearch.font=[NSFont systemFontOfSize:15];self.commandSearch.focusRingType=NSFocusRingTypeNone;self.commandSearch.wantsLayer=YES;self.commandSearch.layer.cornerRadius=8;self.commandSearch.layer.borderWidth=1;self.commandSearch.layer.borderColor=PWGray(.52).CGColor;self.commandSearch.sendsSearchStringImmediately=YES;self.commandSearch.target=self;self.commandSearch.action=@selector(commandSearchChanged:);self.commandSearch.delegate=self;[root addSubview:self.commandSearch];
        NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(16,44,516,274)];scroll.drawsBackground=NO;scroll.hasVerticalScroller=YES;scroll.scrollerStyle=NSScrollerStyleOverlay;self.commandTable=[[NSTableView alloc]initWithFrame:scroll.contentView.bounds];self.commandTable.headerView=nil;self.commandTable.rowHeight=43;self.commandTable.style=NSTableViewStylePlain;self.commandTable.backgroundColor=NSColor.clearColor;self.commandTable.dataSource=self;self.commandTable.delegate=self;self.commandTable.target=self;self.commandTable.doubleAction=@selector(executePaletteSelection:);NSTableColumn *column=[[NSTableColumn alloc]initWithIdentifier:@"command"];column.width=NSWidth(scroll.contentView.bounds)-10;[self.commandTable addTableColumn:column];self.commandTable.columnAutoresizingStyle=NSTableViewUniformColumnAutoresizingStyle;scroll.documentView=self.commandTable;[root addSubview:scroll];
        RuleLine(root,NSMakeRect(20,38,508,1));SmallLabel(root,@"↑ ↓  Select      ↵  Open      Esc  Close",NSMakeRect(20,12,508,19));
    }
    self.commandSearch.stringValue=@"";[self commandSearchChanged:nil];NSRect window=self.window.frame;NSRect frame=self.commandPanel.frame;[self.commandPanel setFrameOrigin:NSMakePoint(NSMidX(window)-NSWidth(frame)/2,NSMaxY(window)-NSHeight(frame)-88)];[self.commandPanel makeKeyAndOrderFront:nil];[self.commandPanel makeFirstResponder:self.commandSearch];
}
- (NSArray<NSDictionary *> *)commandsForQuery:(NSString *)query {
    NSArray *pageNames=@[@"Desk",@"Appearance",@"Focus",@"Screen Time",@"Automation",@"Activity"],*pageSymbols=@[@"square.grid.2x2",@"circle.lefthalf.filled",@"timer",@"hourglass",@"clock.arrow.circlepath",@"chart.bar.xaxis"];NSArray *tags=@[@(TabDesk),@(TabDisplay),@(TabFocus),@(TabScreenTime),@(TabAutomation),@(TabInsights)];
    NSMutableArray *commands=[NSMutableArray array];for(NSUInteger i=0;i<pageNames.count;i++)[commands addObject:@{@"title":pageNames[i],@"icon":pageSymbols[i],@"detail":[NSString stringWithFormat:@"⌘%lu",(unsigned long)i+1],@"type":@"page",@"value":tags[i]}];
    [commands addObjectsFromArray:@[
        @{@"title":self.focusPhase?@"End focus":@"Start focus",@"icon":@"play.circle",@"detail":@"Focus session",@"type":@"action",@"value":NSStringFromSelector(@selector(toggleFocus:))},
        @{@"title":self.paperRequested?@"Disable paper":@"Enable paper",@"icon":@"circle.lefthalf.filled",@"detail":@"Display filter",@"type":@"action",@"value":NSStringFromSelector(@selector(togglePaper:))},
        @{@"title":@"Open reading library",@"icon":@"book.closed",@"detail":@"Paper tools",@"type":@"action",@"value":NSStringFromSelector(@selector(deskLibrary:))},
        @{@"title":@"Import a document",@"icon":@"doc.badge.plus",@"detail":@"Library",@"type":@"action",@"value":NSStringFromSelector(@selector(deskImport:))},
        @{@"title":@"Open Writer",@"icon":@"square.and.pencil",@"detail":@"Paper tools",@"type":@"action",@"value":NSStringFromSelector(@selector(deskWriter:))},
        @{@"title":@"Open quiet browser",@"icon":@"globe",@"detail":@"Paper tools",@"type":@"action",@"value":NSStringFromSelector(@selector(deskBrowser:))},
        @{@"title":@"Open Sketchbook",@"icon":@"pencil.tip",@"detail":@"Paper tools",@"type":@"action",@"value":NSStringFromSelector(@selector(deskSketch:))}
    ]];
    for(NSDictionary *workspace in self.data.workspaces)[commands addObject:@{@"title":workspace[@"name"],@"icon":workspace[@"icon"]?:@"square.grid.2x2",@"detail":@"Workspace",@"type":@"workspace",@"value":workspace[@"id"]}];
    NSArray *apps=query.length?[self searchApps:query]:self.desk.pinnedApps;
    for(NSDictionary *app in apps)[commands addObject:@{@"title":app[@"name"],@"icon":[self launcherIcon:app reading:NO],@"detail":@"Application",@"type":@"record",@"value":@{@"kind":@"app",@"record":app}}];
    for(NSDictionary *item in self.desk.library)[commands addObject:@{@"title":item[@"title"],@"icon":@"doc.text",@"detail":@"Reading library",@"type":@"record",@"value":@{@"kind":@"reading",@"record":item}}];
    if(!query.length)return commands;
    NSMutableArray *filtered=[NSMutableArray array];for(NSDictionary *command in commands)if([command[@"title"] localizedCaseInsensitiveContainsString:query]||[command[@"detail"] localizedCaseInsensitiveContainsString:query])[filtered addObject:command];return filtered;
}
- (void)commandSearchChanged:(id)sender {
    if(!self.commandTable)return;NSString *query=[self.commandSearch.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];self.commandResults=[self commandsForQuery:query];[self.commandTable reloadData];if(self.commandResults.count){[self.commandTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];[self.commandTable scrollRowToVisible:0];}
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView{return tableView==self.commandTable?self.commandResults.count:0;}
- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row{return [PWCommandRow new];}
- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    if(row<0||row>=(NSInteger)self.commandResults.count)return nil;NSDictionary *command=self.commandResults[row];CGFloat width=MIN(NSWidth(tableView.enclosingScrollView.contentView.bounds),column.width)-10;
    NSView *cell=[[NSView alloc]initWithFrame:NSMakeRect(0,0,width,43)];NSImageView *icon=[[NSImageView alloc]initWithFrame:NSMakeRect(12,10,23,23)];icon.image=PWSymbol(command[@"icon"],18,PWMute());[cell addSubview:icon];
    NSTextField *title=AddLabel(cell,command[@"title"],14,NSFontWeightMedium,PWInk(),NSMakeRect(44,10,width-218,24));title.lineBreakMode=NSLineBreakByTruncatingTail;
    NSTextField *detail=SmallLabel(cell,command[@"detail"],NSMakeRect(width-196,11,162,22));detail.alignment=NSTextAlignmentRight;detail.lineBreakMode=NSLineBreakByTruncatingTail;return cell;
}
- (void)executePaletteSelection:(id)sender {
    NSInteger row=self.commandTable.selectedRow;if(row<0||row>=(NSInteger)self.commandResults.count)return;NSDictionary *command=self.commandResults[row];NSString *kind=command[@"type"];id value=command[@"value"];
    [self.commandPanel orderOut:nil];
    if([kind isEqualToString:@"page"]){self.tab=[value integerValue];[self buildStudio];[self showStudio:nil];}
    else if([kind isEqualToString:@"workspace"])[self switchWorkspace:value manual:YES];
    else if([kind isEqualToString:@"record"])[self launchDeskRecord:value];
    else if([kind isEqualToString:@"action"]){SEL action=NSSelectorFromString(value);[NSApp sendAction:action to:self from:nil];}
}
- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)selector {
    if(control==self.commandSearch){
        if(selector==@selector(insertNewline:)){[self executePaletteSelection:nil];return YES;}
        if(selector==@selector(cancelOperation:)){[self.commandPanel orderOut:nil];return YES;}
        if(selector==@selector(moveDown:)||selector==@selector(moveUp:)){if(self.commandResults.count){NSInteger row=MAX(0,MIN((NSInteger)self.commandResults.count-1,self.commandTable.selectedRow+(selector==@selector(moveDown:)?1:-1)));[self.commandTable selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];[self.commandTable scrollRowToVisible:row];}return YES;}
    }
    if(control==self.deskSearch&&selector==@selector(insertNewline:)){if(self.deskResults.count)[self launchDeskRecord:self.deskResults.firstObject];return YES;}
    return NO;
}
- (void)controlTextDidChange:(NSNotification *)notification {
    if(notification.object==self.commandSearch)[self commandSearchChanged:nil];else if(notification.object==self.deskSearch)[self refreshDeskResults];
}
