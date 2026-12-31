#import "DeskTools.h"
#import "WorkspaceData.h"
#import <PDFKit/PDFKit.h>
#import <WebKit/WebKit.h>
#import <QuartzCore/QuartzCore.h>

static NSColor *Ink(void){return [NSColor colorWithWhite:.11 alpha:1];}
static NSColor *Mute(void){return [NSColor colorWithWhite:.46 alpha:1];}
static NSTextField *Text(NSView *parent,NSString *value,CGFloat size,NSFontWeight weight,NSRect frame){
    NSTextField *label=[NSTextField labelWithString:value?:@""];label.font=[NSFont systemFontOfSize:size weight:weight];label.textColor=Ink();label.frame=frame;[parent addSubview:label];return label;
}
static NSTextField *Field(NSView *parent,NSString *value,NSRect frame){
    NSTextField *field=[[NSTextField alloc]initWithFrame:frame];field.stringValue=value?:@"";field.font=[NSFont systemFontOfSize:14];[parent addSubview:field];return field;
}
static NSButton *Button(NSView *parent,NSString *title,id target,SEL action,NSRect frame){
    NSButton *button=[NSButton buttonWithTitle:title target:target action:action];button.frame=frame;button.bezelStyle=NSBezelStyleRounded;button.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];[parent addSubview:button];return button;
}
static NSWindow *ToolWindow(NSString *title,NSSize size){
    NSWindow *window=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,size.width,size.height) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    window.title=title;window.backgroundColor=[NSColor colorWithWhite:.97 alpha:1];window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];window.releasedWhenClosed=NO;window.minSize=NSMakeSize(610,420);[window center];return window;
}
static void Present(NSWindow *window){[NSApp activateIgnoringOtherApps:YES];[window makeKeyAndOrderFront:nil];}
static void Report(NSWindow *window,NSString *title,NSString *detail){
    NSAlert *alert=[NSAlert new];alert.messageText=title;alert.informativeText=detail?:@"";[alert addButtonWithTitle:@"OK"];[alert beginSheetModalForWindow:window completionHandler:nil];
}
static NSError *DeskError(NSString *message){return [NSError errorWithDomain:@"Paperwash.Reading" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];}
static BOOL SafeEntry(NSString *entry){
    if(!entry.length||entry.isAbsolutePath||[entry containsString:@"\\"]||[entry containsString:@"\r"]||[entry containsString:@"\n"]||[entry rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"*?[]"]].location!=NSNotFound)return NO;
    return ![entry.pathComponents containsObject:@".."];
}
static NSData *Unzip(NSString *path,NSArray *arguments,NSUInteger maximum,NSError **error){
    NSTask *task=[NSTask new];task.launchPath=@"/usr/bin/unzip";task.arguments=arguments;NSPipe *pipe=[NSPipe pipe];task.standardOutput=pipe;task.standardError=NSFileHandle.fileHandleWithNullDevice;
    @try{[task launch];} @catch(NSException *exception){if(error)*error=DeskError(exception.reason);return nil;}
    NSMutableData *data=[NSMutableData data];BOOL exceeded=NO;while(YES){NSData *chunk=[pipe.fileHandleForReading readDataOfLength:65536];if(!chunk.length)break;if(data.length+chunk.length>maximum){exceeded=YES;[task terminate];break;}[data appendData:chunk];}
    [pipe.fileHandleForReading closeFile];[task waitUntilExit];if(exceeded||task.terminationStatus!=0){if(error)*error=DeskError(exceeded?@"The EPUB contains an unusually large file.":@"This EPUB could not be opened.");return nil;}return data;
}
static BOOL ExtractEPUB(NSString *path,NSString *folder,NSError **error){
    NSData *listing=Unzip(path,@[@"-Z1",path],4*1024*1024,error);if(!listing)return NO;
    NSString *names=[[NSString alloc]initWithData:listing encoding:NSUTF8StringEncoding];if(!names){if(error)*error=DeskError(@"Unsupported EPUB entry names.");return NO;}
    NSArray *entries=[names componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet];if(entries.count>15000){if(error)*error=DeskError(@"The EPUB contains too many files.");return NO;}
    NSFileManager *files=NSFileManager.defaultManager;NSUInteger total=0;
    for(NSString *name in entries){if(!name.length)continue;if(!SafeEntry(name)){if(error)*error=DeskError(@"The EPUB contains an unsupported path.");return NO;}if([name hasSuffix:@"/"])continue;
        NSString *destination=[folder stringByAppendingPathComponent:name];if(![files createDirectoryAtPath:destination.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:error])return NO;
        NSData *content=Unzip(path,@[@"-p",path,name],32*1024*1024,error);if(!content)return NO;
        total+=content.length;if(total>300*1024*1024){if(error)*error=DeskError(@"The EPUB is too large to extract.");return NO;}
        if(![content writeToFile:destination options:NSDataWritingAtomic error:error])return NO;
    }
    return YES;
}
static NSString *InsideRoot(NSString *root,NSString *relative,NSString *base){
    NSURL *url=[NSURL URLWithString:relative relativeToURL:[NSURL fileURLWithPath:base isDirectory:YES]];if(!url.isFileURL)return nil;NSString *path=url.path.stringByStandardizingPath;
    return [path hasPrefix:[root.stringByStandardizingPath stringByAppendingString:@"/"]]?path:nil;
}
NSArray<NSString *> *PWEPUBChapters(NSString *root,NSError **error){
    NSString *container=[root stringByAppendingPathComponent:@"META-INF/container.xml"];NSXMLDocument *xml=[[NSXMLDocument alloc]initWithContentsOfURL:[NSURL fileURLWithPath:container] options:NSXMLNodeLoadExternalEntitiesNever error:error];
    NSString *relative=[[xml nodesForXPath:@"//*[local-name()='rootfile']/@full-path" error:nil].firstObject stringValue];NSString *opf=relative?InsideRoot(root,relative,root):nil;if(!opf){if(error)*error=DeskError(@"The EPUB has no valid package.");return nil;}
    NSXMLDocument *package=[[NSXMLDocument alloc]initWithContentsOfURL:[NSURL fileURLWithPath:opf] options:NSXMLNodeLoadExternalEntitiesNever error:error];if(!package)return nil;
    NSMutableDictionary *manifest=[NSMutableDictionary dictionary];for(NSXMLElement *item in [package nodesForXPath:@"//*[local-name()='manifest']/*[local-name()='item']" error:nil]){
        NSString *key=[[item attributeForName:@"id"] stringValue],*href=[[item attributeForName:@"href"] stringValue];if(key&&href){NSString *path=InsideRoot(root,href,opf.stringByDeletingLastPathComponent);if(path)manifest[key]=path;}
    }
    NSMutableArray *chapters=[NSMutableArray array];for(NSXMLElement *ref in [package nodesForXPath:@"//*[local-name()='spine']/*[local-name()='itemref']" error:nil]){
        NSString *key=[[ref attributeForName:@"idref"] stringValue];if(key&&manifest[key]&&[NSFileManager.defaultManager fileExistsAtPath:manifest[key]])[chapters addObject:manifest[key]];
    }
    if(!chapters.count&&error)*error=DeskError(@"The EPUB has no readable chapters.");return chapters.count?chapters:nil;
}

@interface PWInkView : NSView
@property NSMutableArray<NSArray *> *strokes;
@property NSMutableArray *current;
@property(copy) void (^changed)(void);
@end
@implementation PWInkView
- (BOOL)isFlipped{return YES;}
- (void)drawRect:(NSRect)dirty{
    [NSColor.whiteColor setFill];NSRectFill(self.bounds);
    [[NSColor colorWithWhite:.94 alpha:1] setStroke];
    for(CGFloat y=30;y<NSHeight(self.bounds);y+=30){NSBezierPath *rule=[NSBezierPath bezierPath];[rule moveToPoint:NSMakePoint(0,y)];[rule lineToPoint:NSMakePoint(NSWidth(self.bounds),y)];[rule stroke];}
    [Ink() setStroke];[Ink() setFill];
    for(NSArray *stroke in self.strokes){NSBezierPath *path=[NSBezierPath bezierPath];path.lineWidth=2.1;path.lineCapStyle=NSLineCapStyleRound;path.lineJoinStyle=NSLineJoinStyleRound;NSUInteger i=0;
        for(NSArray *point in stroke){NSPoint p=NSMakePoint([point[0] doubleValue]*NSWidth(self.bounds),[point[1] doubleValue]*NSHeight(self.bounds));if(i++==0){[path moveToPoint:p];if(stroke.count==1)[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.x-1,p.y-1,2,2)] fill];}else[path lineToPoint:p];}[path stroke];
    }
}
- (void)addPoint:(NSEvent *)event{
    NSPoint p=[self convertPoint:event.locationInWindow fromView:nil];[self.current addObject:@[@(MAX(0,MIN(1,p.x/MAX(1,NSWidth(self.bounds))))),@(MAX(0,MIN(1,p.y/MAX(1,NSHeight(self.bounds)))))]];[self setNeedsDisplay:YES];
}
- (void)mouseDown:(NSEvent *)event{self.current=[NSMutableArray array];[self.strokes addObject:self.current];[self addPoint:event];}
- (void)mouseDragged:(NSEvent *)event{[self addPoint:event];}
- (void)mouseUp:(NSEvent *)event{[self addPoint:event];self.current=nil;if(self.changed)self.changed();}
@end

@interface PWDeskTools () <NSTableViewDataSource,NSTableViewDelegate,NSTextViewDelegate,NSTextFieldDelegate,WKNavigationDelegate>
@property BOOL demo,loadingReader;
@property NSMutableArray<NSMutableDictionary *> *items,*noteItems;
@property NSMutableArray<NSDictionary *> *bookmarks;
@property NSArray *pins;
@property NSMutableArray *sketch;
@property NSString *base;
@property NSWindow *libraryWindow,*readerWindow,*writerWindow,*sketchWindow,*browserWindow;
@property NSTableView *libraryTable,*notesTable;
@property NSTextView *readerText,*writerText;
@property NSTextField *readerPosition,*noteTitle,*address,*browserDetail;
@property PDFView *pdf;
@property WKWebView *epub,*web;
@property NSView *webGate;
@property NSString *epubRoot,*blockedHost;
@property NSURL *pendingURL;
@property NSArray *chapters;
@property NSInteger chapter;
@property NSMutableDictionary *reading,*writing;
@property PWInkView *inkView;
@end
@implementation PWDeskTools
- (instancetype)initWithDemo:(BOOL)demo {return [self initWithDirectory:[PWApplicationSupportPath() stringByAppendingPathComponent:@"Desk"] demo:demo];}
- (instancetype)initWithDirectory:(NSString *)directory demo:(BOOL)demo {
    if((self=[super init])){
        self.demo=demo;self.base=directory;NSDictionary *record=demo?nil:[NSDictionary dictionaryWithContentsOfFile:[self.base stringByAppendingPathComponent:@"desk.plist"]];
        self.items=[NSMutableArray array];for(NSDictionary *item in record[@"library"])[self.items addObject:[item mutableCopy]];
        self.noteItems=[NSMutableArray array];for(NSDictionary *item in record[@"notes"])[self.noteItems addObject:[item mutableCopy]];
        self.pins=record[@"pins"];if(!self.pins){NSMutableArray *defaults=[NSMutableArray array];for(NSString *path in @[@"/System/Applications/Preview.app",@"/System/Applications/Notes.app",@"/Applications/Google Chrome.app",@"/Applications/Safari.app"]){NSDictionary *app=PWAppRecord([NSURL fileURLWithPath:path]);if(app)[defaults addObject:app];}self.pins=defaults;}self.bookmarks=[record[@"bookmarks"] mutableCopy]?:[NSMutableArray array];self.sketch=[record[@"sketch"] mutableCopy]?:[NSMutableArray array];
        if(demo){self.pins=@[@{@"name":@"Preview",@"id":@"com.apple.Preview"},@{@"name":@"Notes",@"id":@"com.apple.Notes"},@{@"name":@"Safari",@"id":@"com.apple.Safari"}];[self.items addObject:[@{@"title":@"Reading collection",@"type":@"pdf",@"position":@8} mutableCopy]];[self.items addObject:[@{@"title":@"Study notes",@"type":@"txt",@"position":@0} mutableCopy]];}
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pdfPositionChanged:) name:PDFViewPageChangedNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(textPositionChanged:) name:NSViewBoundsDidChangeNotification object:nil];
    }return self;
}
- (NSArray *)library{return self.items;}
- (NSArray *)notes{return self.noteItems;}
- (NSArray *)pinnedApps{return self.pins;}
- (void)setPinnedApplications:(NSArray *)apps{self.pins=apps?:@[];[self save];if(self.onChange)self.onChange();}
- (BOOL)available{return !self.canOpenTool||self.canOpenTool();}
- (void)save{
    if(self.demo)return;
    if(![NSFileManager.defaultManager createDirectoryAtPath:self.base withIntermediateDirectories:YES attributes:nil error:nil])return;
    NSDictionary *record=@{@"library":self.items,@"notes":self.noteItems,@"pins":self.pins,@"bookmarks":self.bookmarks,@"sketch":self.sketch};
    [record writeToFile:[self.base stringByAppendingPathComponent:@"desk.plist"] atomically:YES];
}
- (void)changed{[self save];if(self.onChange)self.onChange();}
- (NSTableView *)tableIn:(NSView *)parent frame:(NSRect)frame identifier:(NSString *)identifier{
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:frame];scroll.hasVerticalScroller=YES;scroll.borderType=NSBezelBorder;scroll.autoresizingMask=NSViewHeightSizable;
    NSTableView *table=[[NSTableView alloc]initWithFrame:scroll.contentView.bounds];table.identifier=identifier;table.dataSource=self;table.delegate=self;table.headerView=nil;table.rowHeight=36;table.style=NSTableViewStylePlain;
    NSTableColumn *column=[[NSTableColumn alloc]initWithIdentifier:@"title"];column.width=frame.size.width-22;[table addTableColumn:column];table.columnAutoresizingStyle=NSTableViewUniformColumnAutoresizingStyle;scroll.documentView=table;[parent addSubview:scroll];return table;
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView{return tableView==self.libraryTable?self.items.count:self.noteItems.count;}
- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row{
    NSArray *records=tableView==self.libraryTable?self.items:self.noteItems;if(row<0||row>=(NSInteger)records.count)return nil;
    NSDictionary *record=records[row];NSTextField *label=[NSTextField labelWithString:record[@"title"]?:@"Untitled"];label.lineBreakMode=NSLineBreakByTruncatingTail;label.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];return label;
}
- (void)tableViewSelectionDidChange:(NSNotification *)notification{if(notification.object==self.notesTable)[self selectNote];}
- (void)openLibrary {
    if(![self available])return;
    if(!self.libraryWindow){
        self.libraryWindow=ToolWindow(@"Paperwash · Library",NSMakeSize(800,530));NSView *root=self.libraryWindow.contentView;
        NSTextField *title=Text(root,@"Your reading room",32,NSFontWeightRegular,NSMakeRect(24,475,750,43));title.font=[NSFont fontWithName:@"Georgia" size:31];title.autoresizingMask=NSViewMinYMargin;
        self.libraryTable=[self tableIn:root frame:NSMakeRect(24,68,752,388) identifier:@"library"];self.libraryTable.enclosingScrollView.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;self.libraryTable.target=self;self.libraryTable.doubleAction=@selector(openSelectedReading:);
        Button(root,@"Import files…",self,@selector(importFiles:),NSMakeRect(24,19,124,34));Button(root,@"Open",self,@selector(openSelectedReading:),NSMakeRect(155,19,99,34));Button(root,@"Highlights & notes",self,@selector(showLibraryHighlights:),NSMakeRect(261,19,153,34));Button(root,@"Remove from library",self,@selector(removeReading:),NSMakeRect(422,19,162,34));
    }
    [self.libraryTable reloadData];Present(self.libraryWindow);
}
- (void)importFiles:(id)sender {
    NSOpenPanel *panel=[NSOpenPanel openPanel];panel.allowedFileTypes=@[@"pdf",@"epub",@"txt",@"md",@"markdown"];panel.allowsMultipleSelection=YES;panel.canChooseDirectories=NO;
    [panel beginSheetModalForWindow:self.libraryWindow completionHandler:^(NSModalResponse response){if(response!=NSModalResponseOK)return;NSMutableDictionary *last=nil;for(NSURL *url in panel.URLs)last=[self importURL:url]?:last;[self.libraryTable reloadData];if(last)[self openReader:last];}];
}
- (NSMutableDictionary *)importURL:(NSURL *)url {
    NSString *type=url.pathExtension.lowercaseString;for(NSMutableDictionary *item in self.items)if([item[@"original"] isEqualToString:url.path])return item;
    NSString *identifier=NSUUID.UUID.UUIDString,*folder=[self.base stringByAppendingPathComponent:@"Library"],*name=[identifier stringByAppendingPathExtension:type];NSError *error=nil;
    NSFileManager *files=NSFileManager.defaultManager;if(![files createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&error]||![files copyItemAtPath:url.path toPath:[folder stringByAppendingPathComponent:name] error:&error]){Report(self.libraryWindow,@"Could not import file",error.localizedDescription);return nil;}
    NSMutableDictionary *record=[@{@"id":identifier,@"title":url.lastPathComponent.stringByDeletingPathExtension,@"file":name,@"original":url.path,@"type":type,@"position":@0,@"highlights":@[]} mutableCopy];
    [self.items insertObject:record atIndex:0];[self changed];return record;
}
- (NSString *)readingPath:(NSDictionary *)record{return [[self.base stringByAppendingPathComponent:@"Library"] stringByAppendingPathComponent:record[@"file"]];}
- (void)openSelectedReading:(id)sender{NSInteger row=self.libraryTable.selectedRow;if(row>=0&&row<(NSInteger)self.items.count)[self openReader:self.items[row]];}
- (void)removeReading:(id)sender{
    NSInteger row=self.libraryTable.selectedRow;if(row<0||row>=(NSInteger)self.items.count)return;NSMutableDictionary *record=self.items[row];
    NSAlert *alert=[NSAlert new];alert.messageText=@"Remove this library item?";alert.informativeText=@"The imported copy and its reading notes will be removed. Your original document stays available.";[alert addButtonWithTitle:@"Remove"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.libraryWindow completionHandler:^(NSModalResponse response){if(response!=NSAlertFirstButtonReturn)return;if(self.reading==record){[self.readerWindow orderOut:nil];self.reading=nil;}[NSFileManager.defaultManager removeItemAtPath:[self readingPath:record] error:nil];NSString *unpacked=[[self.base stringByAppendingPathComponent:@"EPUB"] stringByAppendingPathComponent:record[@"id"]];[NSFileManager.defaultManager removeItemAtPath:unpacked error:nil];[self.items removeObject:record];[self changed];[self.libraryTable reloadData];}];
}
- (NSScrollView *)textArea:(NSView *)root frame:(NSRect)frame editable:(BOOL)editable {
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:frame];scroll.borderType=NSBezelBorder;scroll.hasVerticalScroller=YES;scroll.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    NSTextView *view=[[NSTextView alloc]initWithFrame:NSMakeRect(0,0,frame.size.width,frame.size.height)];view.richText=NO;view.editable=editable;view.selectable=YES;view.verticallyResizable=YES;view.horizontallyResizable=NO;view.autoresizingMask=NSViewWidthSizable;view.textContainer.widthTracksTextView=YES;view.textContainerInset=NSMakeSize(28,26);view.font=[NSFont fontWithName:@"Georgia" size:17]?:[NSFont systemFontOfSize:17];view.textColor=Ink();view.backgroundColor=NSColor.whiteColor;scroll.documentView=view;[root addSubview:scroll];return scroll;
}
- (void)openReader:(NSDictionary *)record {
    if(![self available]||self.demo||!record[@"file"])return;
    [self save];self.reading=(NSMutableDictionary *)record;self.loadingReader=YES;self.pdf=nil;self.epub=nil;self.readerText=nil;self.chapters=nil;
    if(!self.readerWindow){self.readerWindow=ToolWindow(@"Paperwash · Reader",NSMakeSize(920,660));self.readerWindow.minSize=NSMakeSize(910,420);}
    self.readerWindow.title=[NSString stringWithFormat:@"%@ · Paperwash",record[@"title"]];NSView *root=[[NSView alloc]initWithFrame:NSMakeRect(0,0,NSWidth(self.readerWindow.contentView.bounds),NSHeight(self.readerWindow.contentView.bounds))];self.readerWindow.contentView=root;
    CGFloat width=NSWidth(root.bounds),height=NSHeight(root.bounds);NSRect area=NSMakeRect(18,18,width-36,height-76);
    NSArray *titles=@[@"‹ Previous",@"Next ›",@"−",@"＋",@"Two pages",@"Highlight",@"Notes",@"Split with Writer"];NSArray *actions=@[NSStringFromSelector(@selector(previousPage:)),NSStringFromSelector(@selector(nextPage:)),NSStringFromSelector(@selector(zoomOut:)),NSStringFromSelector(@selector(zoomIn:)),NSStringFromSelector(@selector(twoPages:)),NSStringFromSelector(@selector(highlight:)),NSStringFromSelector(@selector(showReadingHighlights:)),NSStringFromSelector(@selector(splitReaderWriter:))];CGFloat x=18;for(NSUInteger i=0;i<titles.count;i++){CGFloat buttonWidth=i<2?93:i<4?38:i==4?92:i==5?96:i==6?72:125;NSButton *b=Button(root,titles[i],self,NSSelectorFromString(actions[i]),NSMakeRect(x,height-45,buttonWidth,32));b.autoresizingMask=NSViewMinYMargin;x+=buttonWidth+5;}
    self.readerPosition=Text(root,@"",13,NSFontWeightMedium,NSMakeRect(width-190,height-40,172,22));self.readerPosition.alignment=NSTextAlignmentRight;self.readerPosition.autoresizingMask=NSViewMinXMargin|NSViewMinYMargin;
    NSString *path=[self readingPath:record],*type=record[@"type"];NSError *error=nil;
    if([type isEqualToString:@"pdf"]){
        self.pdf=[[PDFView alloc]initWithFrame:area];self.pdf.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;self.pdf.backgroundColor=[NSColor colorWithWhite:.91 alpha:1];self.pdf.autoScales=YES;self.pdf.displayMode=kPDFDisplaySinglePageContinuous;
        self.pdf.document=[[PDFDocument alloc]initWithURL:[NSURL fileURLWithPath:path]];[root addSubview:self.pdf];
        if(!self.pdf.document.pageCount){self.loadingReader=NO;Present(self.readerWindow);Report(self.readerWindow,@"PDF unavailable",@"The file is damaged or locked.");return;}
        NSUInteger index=MIN(self.pdf.document.pageCount-1,[record[@"position"] unsignedIntegerValue]);[self.pdf goToPage:[self.pdf.document pageAtIndex:index]];[self restorePDFHighlights];
    }else if([type isEqualToString:@"epub"]){
        self.epubRoot=[[self.base stringByAppendingPathComponent:@"EPUB"] stringByAppendingPathComponent:record[@"id"]];NSString *marker=[self.epubRoot stringByAppendingPathComponent:@".paperwash-ready"];
        if(![NSFileManager.defaultManager fileExistsAtPath:marker]){
            if(!ExtractEPUB(path,self.epubRoot,&error)){self.loadingReader=NO;Present(self.readerWindow);Report(self.readerWindow,@"EPUB unavailable",error.localizedDescription);return;}
            [[NSData data] writeToFile:marker atomically:YES];
        }
        self.chapters=PWEPUBChapters(self.epubRoot,&error);if(!self.chapters.count){self.loadingReader=NO;Present(self.readerWindow);Report(self.readerWindow,@"EPUB unavailable",error.localizedDescription);return;}
        WKWebViewConfiguration *configuration=[WKWebViewConfiguration new];configuration.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
        NSString *css=@"document.documentElement.style.filter='grayscale(1)'; const s=document.createElement('style');s.textContent='body{font-family:Georgia,serif!important;font-size:19px!important;line-height:1.65!important;max-width:780px!important;margin:28px auto!important;} img{max-width:100%!important;}';document.head.appendChild(s);";
        [configuration.userContentController addUserScript:[[WKUserScript alloc]initWithSource:css injectionTime:WKUserScriptInjectionTimeAtDocumentEnd forMainFrameOnly:YES]];
        self.epub=[[WKWebView alloc]initWithFrame:area configuration:configuration];self.epub.navigationDelegate=self;self.epub.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;[root addSubview:self.epub];self.chapter=MIN(self.chapters.count-1,[record[@"position"] unsignedIntegerValue]);[self loadChapter];
    }else{
        NSScrollView *scroll=[self textArea:root frame:area editable:NO];self.readerText=scroll.documentView;NSString *content=[NSString stringWithContentsOfFile:path usedEncoding:NULL error:&error];
        self.readerText.string=content?:@"";self.readerText.font=[NSFont fontWithName:@"Georgia" size:17]?:[NSFont systemFontOfSize:17];if(!content){Present(self.readerWindow);Report(self.readerWindow,@"Text unavailable",error.localizedDescription);}
        [self.readerText.layoutManager ensureLayoutForTextContainer:self.readerText.textContainer];[scroll.contentView scrollToPoint:NSMakePoint(0,[record[@"position"] doubleValue])];scroll.contentView.postsBoundsChangedNotifications=YES;
    }
    self.loadingReader=NO;[self pdfPositionChanged:nil];[self updateReadingPosition];Present(self.readerWindow);
}
- (void)loadChapter {if(!self.chapters.count)return;self.chapter=MAX(0,MIN(self.chapter,(NSInteger)self.chapters.count-1));[self.epub loadFileURL:[NSURL fileURLWithPath:self.chapters[self.chapter]] allowingReadAccessToURL:[NSURL fileURLWithPath:self.epubRoot isDirectory:YES]];self.reading[@"position"]=@(self.chapter);[self updateReadingPosition];[self save];}
- (void)pdfPositionChanged:(NSNotification *)notification{
    if(self.loadingReader||!self.pdf.document.pageCount||!self.reading||!self.pdf.currentPage||(notification&&notification.object!=self.pdf))return;NSUInteger index=[self.pdf.document indexForPage:self.pdf.currentPage];if(index==NSNotFound)return;self.reading[@"position"]=@(index);[self updateReadingPosition];[self save];
}
- (void)textPositionChanged:(NSNotification *)notification{
    if(!self.loadingReader&&self.readerText&&notification.object==self.readerText.enclosingScrollView.contentView){self.reading[@"position"]=@(NSMinY(self.readerText.visibleRect));[self save];}
}
- (void)updateReadingPosition{
    if(self.pdf.document.pageCount)self.readerPosition.stringValue=[NSString stringWithFormat:@"Page %lu / %lu",(unsigned long)([self.reading[@"position"] unsignedIntegerValue]+1),(unsigned long)self.pdf.document.pageCount];
    else if(self.epub)self.readerPosition.stringValue=[NSString stringWithFormat:@"Chapter %ld / %lu",(long)self.chapter+1,(unsigned long)self.chapters.count];else self.readerPosition.stringValue=@"Text document";
}
- (void)previousPage:(id)sender{if(self.pdf)[self.pdf goToPreviousPage:nil];else if(self.epub){self.chapter--;[self loadChapter];}else [self.readerText pageUp:nil];}
- (void)nextPage:(id)sender{if(self.pdf)[self.pdf goToNextPage:nil];else if(self.epub){self.chapter++;[self loadChapter];}else [self.readerText pageDown:nil];}
- (void)zoom:(CGFloat)factor{if(self.pdf){self.pdf.autoScales=NO;self.pdf.scaleFactor=MAX(.35,MIN(4,self.pdf.scaleFactor*factor));}else if(self.epub){[self.epub evaluateJavaScript:[NSString stringWithFormat:@"document.body.style.zoom=(parseFloat(document.body.style.zoom)||1)*%f",factor] completionHandler:nil];}else if(self.readerText){self.readerText.font=[NSFont fontWithName:@"Georgia" size:MAX(10,MIN(36,self.readerText.font.pointSize*factor))];}}
- (void)zoomIn:(id)sender{[self zoom:1.15];}
- (void)zoomOut:(id)sender{[self zoom:1/1.15];}
- (void)twoPages:(id)sender{if(self.pdf)self.pdf.displayMode=self.pdf.displayMode==kPDFDisplayTwoUpContinuous?kPDFDisplaySinglePageContinuous:kPDFDisplayTwoUpContinuous;}
- (void)restorePDFHighlights {
    NSMutableArray *selections=[NSMutableArray array];for(NSDictionary *item in self.reading[@"highlights"])for(NSDictionary *mark in item[@"marks"]){
        NSInteger page=[mark[@"page"] integerValue];if(page<0||page>=(NSInteger)self.pdf.document.pageCount)continue;PDFSelection *selection=[[self.pdf.document pageAtIndex:page] selectionForRect:NSRectFromString(mark[@"rect"])];if(selection){selection.color=[NSColor colorWithWhite:.55 alpha:.35];[selections addObject:selection];}}
    self.pdf.highlightedSelections=selections;
}
- (void)saveHighlight:(NSString *)string{
    if(!string.length){Report(self.readerWindow,@"Select a passage",@"Select text in your document, then add a highlight or note.");return;}
    NSAlert *alert=[NSAlert new];alert.messageText=@"Add a reading note";alert.informativeText=string.length>280?[string substringToIndex:280]:string;
    NSTextField *note=[[NSTextField alloc]initWithFrame:NSMakeRect(0,0,340,32)];note.placeholderString=@"Optional margin note";alert.accessoryView=note;[alert addButtonWithTitle:@"Save highlight"];[alert addButtonWithTitle:@"Cancel"];
    NSMutableDictionary *record=self.reading;[alert beginSheetModalForWindow:self.readerWindow completionHandler:^(NSModalResponse response){if(response!=NSAlertFirstButtonReturn)return;NSMutableArray *highlights=[record[@"highlights"] mutableCopy]?:[NSMutableArray array];NSMutableArray *marks=[NSMutableArray array];if(self.pdf.currentSelection){for(PDFSelection *line in self.pdf.currentSelection.selectionsByLine)for(PDFPage *page in line.pages)[marks addObject:@{@"page":@([self.pdf.document indexForPage:page]),@"rect":NSStringFromRect([line boundsForPage:page])}];}[highlights addObject:@{@"text":string,@"note":note.stringValue,@"position":record[@"position"]?:@0,@"marks":marks}];record[@"highlights"]=highlights;if(self.pdf)[self restorePDFHighlights];[self save];}];
}
- (void)highlight:(id)sender{
    if(self.epub){[self.epub evaluateJavaScript:@"window.getSelection().toString()" completionHandler:^(id result,NSError *error){[self saveHighlight:[result isKindOfClass:NSString.class]?result:@""];}];return;}
    NSString *selection=self.pdf?self.pdf.currentSelection.string:[self.readerText.string substringWithRange:self.readerText.selectedRange];[self saveHighlight:selection];
}
- (void)showHighlights:(NSArray *)records window:(NSWindow *)window{
    NSMutableString *text=[NSMutableString string];for(NSDictionary *record in records)for(NSDictionary *item in record[@"highlights"]){[text appendFormat:@"%@\n%@\n%@\n\n",record[@"title"],item[@"text"],item[@"note"]?:@""];}
    NSAlert *alert=[NSAlert new];alert.messageText=@"Highlights & margin notes";NSView *panel=[[NSView alloc]initWithFrame:NSMakeRect(0,0,480,310)];NSScrollView *scroll=[self textArea:panel frame:panel.bounds editable:NO];[(NSTextView *)scroll.documentView setString:text.length?text:@"Your saved passages appear here."];alert.accessoryView=panel;[alert addButtonWithTitle:@"Done"];[alert addButtonWithTitle:@"Copy all"];[alert beginSheetModalForWindow:window completionHandler:^(NSModalResponse response){if(response==NSAlertSecondButtonReturn){[NSPasteboard.generalPasteboard clearContents];[NSPasteboard.generalPasteboard setString:text forType:NSPasteboardTypeString];}}];
}
- (void)showLibraryHighlights:(id)sender{[self showHighlights:self.items window:self.libraryWindow];}
- (void)showReadingHighlights:(id)sender{if(self.reading)[self showHighlights:@[self.reading] window:self.readerWindow];}
- (void)splitReaderWriter:(id)sender {
    if(![self available])return;[self openWriter];NSScreen *screen=self.readerWindow.screen?:NSScreen.mainScreen;NSRect frame=screen.visibleFrame;CGFloat width=(frame.size.width-14)/2;
    if(width<910){Report(self.readerWindow,@"Split view",@"A wider display is needed to arrange both full tool windows side by side.");return;}
    [self.readerWindow setFrame:NSMakeRect(NSMinX(frame),NSMinY(frame),width,frame.size.height) display:YES];[self.writerWindow setFrame:NSMakeRect(NSMaxX(frame)-width,NSMinY(frame),width,frame.size.height) display:YES];[self.readerWindow orderFront:nil];Present(self.writerWindow);
}
- (void)openWriter {
    if(![self available])return;
    if(!self.writerWindow){
        self.writerWindow=ToolWindow(@"Paperwash · Writer",NSMakeSize(940,650));NSView *root=self.writerWindow.contentView;
        NSTextField *title=Text(root,@"A quiet place to write.",27,NSFontWeightRegular,NSMakeRect(22,600,875,40));title.font=[NSFont fontWithName:@"Georgia" size:26];title.autoresizingMask=NSViewMinYMargin;
        self.notesTable=[self tableIn:root frame:NSMakeRect(22,65,225,512) identifier:@"notes"];
        self.noteTitle=Field(root,@"",NSMakeRect(263,542,655,35));self.noteTitle.font=[NSFont systemFontOfSize:18 weight:NSFontWeightMedium];self.noteTitle.placeholderString=@"Title";self.noteTitle.delegate=self;self.noteTitle.autoresizingMask=NSViewWidthSizable|NSViewMinYMargin;
        NSScrollView *scroll=[self textArea:root frame:NSMakeRect(263,65,655,466) editable:YES];self.writerText=scroll.documentView;self.writerText.delegate=self;self.writerText.font=[NSFont monospacedSystemFontOfSize:15 weight:NSFontWeightRegular];
        Button(root,@"New note",self,@selector(newNote:),NSMakeRect(22,20,109,32));Button(root,@"Export .md…",self,@selector(exportNote:),NSMakeRect(137,20,110,32));Button(root,@"Delete note…",self,@selector(deleteNote:),NSMakeRect(263,20,115,32));Text(root,@"Markdown  ·  Saved locally",12,NSFontWeightMedium,NSMakeRect(386,26,420,22)).textColor=Mute();
    }
    [self.notesTable reloadData];if(!self.noteItems.count)[self newNote:nil];else if(!self.writing){[self.notesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];[self selectNote];}Present(self.writerWindow);
}
- (void)newNote:(id)sender{
    NSMutableDictionary *note=[@{@"id":NSUUID.UUID.UUIDString,@"title":@"Untitled note",@"text":@""} mutableCopy];[self.noteItems insertObject:note atIndex:0];[self.notesTable reloadData];[self.notesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];[self selectNote];[self changed];[self.writerWindow makeFirstResponder:self.noteTitle];
}
- (void)selectNote{
    NSInteger index=self.notesTable.selectedRow;if(index<0||index>=(NSInteger)self.noteItems.count)return;self.writing=self.noteItems[index];self.noteTitle.stringValue=self.writing[@"title"];self.writerText.string=self.writing[@"text"]?:@"";
}
- (void)textDidChange:(NSNotification *)notification{if(notification.object==self.writerText&&self.writing){self.writing[@"text"]=self.writerText.string;[self save];}}
- (void)controlTextDidChange:(NSNotification *)notification{if(notification.object==self.noteTitle&&self.writing){self.writing[@"title"]=self.noteTitle.stringValue.length?self.noteTitle.stringValue:@"Untitled note";[self save];NSInteger row=self.notesTable.selectedRow;if(row>=0)[self.notesTable reloadDataForRowIndexes:[NSIndexSet indexSetWithIndex:row] columnIndexes:[NSIndexSet indexSetWithIndex:0]];}}
- (void)deleteNote:(id)sender {
    if(!self.writing)return;NSMutableDictionary *note=self.writing;NSAlert *alert=[NSAlert new];alert.messageText=@"Delete this note?";alert.informativeText=note[@"title"];[alert addButtonWithTitle:@"Delete"];[alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:self.writerWindow completionHandler:^(NSModalResponse response){if(response!=NSAlertFirstButtonReturn)return;[self.noteItems removeObject:note];self.writing=nil;[self.notesTable reloadData];[self changed];if(self.noteItems.count){[self.notesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];[self selectNote];}else [self newNote:nil];}];
}
- (void)exportNote:(id)sender{
    if(!self.writing)return;NSSavePanel *panel=[NSSavePanel savePanel];panel.allowedFileTypes=@[@"md"];panel.nameFieldStringValue=[self.writing[@"title"] stringByAppendingPathExtension:@"md"];
    [panel beginSheetModalForWindow:self.writerWindow completionHandler:^(NSModalResponse response){if(response!=NSModalResponseOK)return;NSError *error=nil;if(![self.writerText.string writeToURL:panel.URL atomically:YES encoding:NSUTF8StringEncoding error:&error])Report(self.writerWindow,@"Export failed",error.localizedDescription);}];
}
- (void)openSketch {
    if(![self available])return;
    if(!self.sketchWindow){self.sketchWindow=ToolWindow(@"Paperwash · Sketchbook",NSMakeSize(900,640));NSView *root=self.sketchWindow.contentView;
        NSTextField *title=Text(root,@"Sketchbook",29,NSFontWeightRegular,NSMakeRect(22,586,440,42));title.font=[NSFont fontWithName:@"Georgia" size:28];title.autoresizingMask=NSViewMinYMargin;
        self.inkView=[[PWInkView alloc]initWithFrame:NSMakeRect(22,18,856,550)];self.inkView.strokes=self.sketch;self.inkView.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;__weak PWDeskTools *weak=self;self.inkView.changed=^{[weak save];};[root addSubview:self.inkView];
        NSButton *undo=Button(root,@"Undo",self,@selector(undoStroke:),NSMakeRect(553,593,80,32)),*clear=Button(root,@"Clear…",self,@selector(clearSketch:),NSMakeRect(638,593,94,32)),*export=Button(root,@"Export PNG…",self,@selector(exportSketch:),NSMakeRect(737,593,141,32));for(NSButton *button in @[undo,clear,export])button.autoresizingMask=NSViewMinXMargin|NSViewMinYMargin;
    }Present(self.sketchWindow);
}
- (void)undoStroke:(id)sender {if(self.sketch.count){[self.sketch removeLastObject];[self.inkView setNeedsDisplay:YES];[self save];}}
- (void)clearSketch:(id)sender {
    NSAlert *alert=[NSAlert new];alert.messageText=@"Clear this page?";[alert addButtonWithTitle:@"Clear"];[alert addButtonWithTitle:@"Cancel"];[alert beginSheetModalForWindow:self.sketchWindow completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn){[self.sketch removeAllObjects];[self.inkView setNeedsDisplay:YES];[self save];}}];
}
- (void)exportSketch:(id)sender {
    NSSavePanel *panel=[NSSavePanel savePanel];panel.allowedFileTypes=@[@"png"];panel.nameFieldStringValue=@"Paperwash sketch.png";[panel beginSheetModalForWindow:self.sketchWindow completionHandler:^(NSModalResponse response){if(response!=NSModalResponseOK)return;NSBitmapImageRep *rep=[self.inkView bitmapImageRepForCachingDisplayInRect:self.inkView.bounds];[self.inkView cacheDisplayInRect:self.inkView.bounds toBitmapImageRep:rep];NSError *error=nil;if(![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToURL:panel.URL options:NSDataWritingAtomic error:&error])Report(self.sketchWindow,@"Export failed",error.localizedDescription);}];
}
- (void)openBrowser {
    if(![self available])return;
    if(!self.browserWindow){
        self.browserWindow=ToolWindow(@"Paperwash · Quiet browser",NSMakeSize(980,690));NSView *root=self.browserWindow.contentView;
        NSButton *back=Button(root,@"‹",self,@selector(webBack:),NSMakeRect(16,644,42,31)),*forward=Button(root,@"›",self,@selector(webForward:),NSMakeRect(62,644,42,31));back.autoresizingMask=forward.autoresizingMask=NSViewMinYMargin;
        self.address=Field(root,@"",NSMakeRect(112,644,454,33));self.address.placeholderString=@"Search Google or enter a web address";self.address.target=self;self.address.action=@selector(webGo:);self.address.autoresizingMask=NSViewWidthSizable|NSViewMinYMargin;
        NSArray *buttons=@[Button(root,@"Go",self,@selector(webGo:),NSMakeRect(571,644,49,32)),Button(root,@"Read article",self,@selector(saveArticle:),NSMakeRect(624,644,114,32)),Button(root,@"Bookmarks",self,@selector(webBookmarks:),NSMakeRect(742,644,109,32)),Button(root,@"Open HTML…",self,@selector(openLocalHTML:),NSMakeRect(855,644,112,32))];
        for(NSButton *button in buttons)button.autoresizingMask=NSViewMinXMargin|NSViewMinYMargin;
        WKWebViewConfiguration *configuration=[WKWebViewConfiguration new];configuration.mediaTypesRequiringUserActionForPlayback=WKAudiovisualMediaTypeAll;
        configuration.preferences.javaScriptCanOpenWindowsAutomatically=NO;
        NSString *css=@"const style=document.createElement('style');style.textContent='*,*::before,*::after{animation:none!important;transition:none!important;scroll-behavior:auto!important;} img,video,canvas,svg{filter:grayscale(1)!important;} html{filter:grayscale(1)!important;}';document.head.appendChild(style);for(const m of document.querySelectorAll('video,audio')){m.autoplay=false;}";[configuration.userContentController addUserScript:[[WKUserScript alloc]initWithSource:css injectionTime:WKUserScriptInjectionTimeAtDocumentEnd forMainFrameOnly:NO]];
        self.web=[[WKWebView alloc]initWithFrame:NSMakeRect(0,31,980,607) configuration:configuration];self.web.navigationDelegate=self;self.web.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;[root addSubview:self.web];
        self.browserDetail=Text(root,@"Quiet browser  ·  Website limits apply",12,NSFontWeightMedium,NSMakeRect(17,6,890,22));self.browserDetail.textColor=Mute();self.browserDetail.autoresizingMask=NSViewWidthSizable;
        [self.web loadHTMLString:@"<html><body style='font-family:Georgia;background:#fafafa;color:#222;display:grid;place-items:center;height:94vh;text-align:center'><div><p style='font:12px -apple-system,sans-serif;letter-spacing:3px;color:#888'>PAPERWASH</p><h1 style='font-size:48px;font-weight:400;margin:24px'>Space to think.</h1><p style='font:15px -apple-system,sans-serif;color:#777'>Search, read, or open local HTML.</p></div></body></html>" baseURL:nil];
    }Present(self.browserWindow);[self.browserWindow makeFirstResponder:self.address];[self updateBrowserRestriction];
}
- (void)webGo:(id)sender {
    NSString *value=[self.address.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!value.length)return;NSURL *url=nil;
    if([value hasPrefix:@"https://"]||[value hasPrefix:@"http://"])url=[NSURL URLWithString:value];
    else if(![value containsString:@" "]&&[value containsString:@"."])url=[NSURL URLWithString:[@"https://" stringByAppendingString:value]];
    else {NSURLComponents *search=[NSURLComponents componentsWithString:@"https://www.google.com/search"];search.queryItems=@[[NSURLQueryItem queryItemWithName:@"q" value:value]];url=search.URL;}
    if(url)[self.web loadRequest:[NSURLRequest requestWithURL:url]];
}
- (void)webBack:(id)sender {[self clearWebGate];if(self.web.canGoBack)[self.web goBack];}
- (void)webForward:(id)sender {[self clearWebGate];if(self.web.canGoForward)[self.web goForward];}
- (void)openLocalHTML:(id)sender{
    NSOpenPanel *panel=[NSOpenPanel openPanel];panel.allowedFileTypes=@[@"html",@"htm"];[panel beginSheetModalForWindow:self.browserWindow completionHandler:^(NSModalResponse response){if(response==NSModalResponseOK){[self clearWebGate];[self.web loadFileURL:panel.URL allowingReadAccessToURL:panel.URL.URLByDeletingLastPathComponent];}}];
}
- (NSString *)activeBrowserHost {
    if(!self.browserWindow.visible||!self.browserWindow.keyWindow||!NSApp.active||self.webGate)return nil;
    return self.web.URL.host.lowercaseString;
}
- (void)clearWebGate{[self.webGate removeFromSuperview];self.webGate=nil;self.blockedHost=nil;self.pendingURL=nil;}
- (void)showWebGate:(NSString *)host restriction:(NSDictionary *)rule url:(NSURL *)url {
    [self clearWebGate];self.blockedHost=host;self.pendingURL=url;
    NSView *root=self.browserWindow.contentView;self.webGate=[[NSView alloc]initWithFrame:self.web.frame];self.webGate.wantsLayer=YES;self.webGate.layer.backgroundColor=[NSColor colorWithWhite:.97 alpha:1].CGColor;self.webGate.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    NSView *card=[[NSView alloc]initWithFrame:NSMakeRect(MAX(10,(NSWidth(self.webGate.bounds)-470)/2),MAX(10,(NSHeight(self.webGate.bounds)-280)/2),470,280)];card.wantsLayer=YES;card.layer.backgroundColor=NSColor.whiteColor.CGColor;card.layer.cornerRadius=18;card.layer.borderWidth=1;card.layer.borderColor=[NSColor colorWithWhite:.85 alpha:1].CGColor;card.autoresizingMask=NSViewMinXMargin|NSViewMaxXMargin|NSViewMinYMargin|NSViewMaxYMargin;[self.webGate addSubview:card];
    Text(card,@"PAPERWASH   /   WEBSITE LIMIT",11,NSFontWeightSemibold,NSMakeRect(26,235,418,22)).textColor=Mute();
    NSTextField *title=Text(card,host,30,NSFontWeightRegular,NSMakeRect(26,181,418,46));title.font=[NSFont fontWithName:@"Georgia" size:29];title.lineBreakMode=NSLineBreakByTruncatingTail;
    Text(card,rule[@"reason"]?:@"This website is restricted",14,NSFontWeightMedium,NSMakeRect(26,143,418,25));
    NSDate *until=rule[@"until"];NSString *when=until?[NSDateFormatter localizedStringFromDate:until dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle]:@"Available according to your rules";Text(card,when,13,NSFontWeightRegular,NSMakeRect(26,113,418,23)).textColor=Mute();
    Button(card,@"Back to reading",self,@selector(webBack:),NSMakeRect(26,34,203,40));Button(card,@"Five more minutes…",self,@selector(webGrace:),NSMakeRect(241,34,203,40));[root addSubview:self.webGate];
}
- (void)webGrace:(id)sender {
    if(!self.blockedHost||!self.websiteGrace)return;NSString *host=self.blockedHost;NSURL *url=self.pendingURL;
    self.websiteGrace(host,^(BOOL allowed){if(allowed){[self clearWebGate];if(url)[self.web loadRequest:[NSURLRequest requestWithURL:url]];Present(self.browserWindow);}});
}
- (void)updateBrowserRestriction{
    if(!self.web||!self.browserWindow.visible||!self.websiteRestriction)return;NSString *host=self.blockedHost?:self.web.URL.host.lowercaseString;if(!host.length)return;NSDictionary *rule=self.websiteRestriction(host);
    if(rule&&!self.webGate)[self showWebGate:host restriction:rule url:nil];
    else if(!rule&&self.webGate){NSURL *pending=self.pendingURL;[self clearWebGate];if(pending)[self.web loadRequest:[NSURLRequest requestWithURL:pending]];}
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler{
    NSURL *url=navigationAction.request.URL;
    if(webView==self.epub){BOOL local=url.isFileURL&&[url.path.stringByStandardizingPath hasPrefix:[self.epubRoot.stringByStandardizingPath stringByAppendingString:@"/"]];decisionHandler(local?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);return;}
    if(navigationAction.targetFrame&&!navigationAction.targetFrame.mainFrame){decisionHandler(WKNavigationActionPolicyAllow);return;}
    NSString *host=url.host.lowercaseString;NSDictionary *rule=host.length&&self.websiteRestriction?self.websiteRestriction(host):nil;
    if(rule){[self showWebGate:host restriction:rule url:url];decisionHandler(WKNavigationActionPolicyCancel);return;}
    [self clearWebGate];
    if(![@[@"http",@"https",@"file",@"about"] containsObject:url.scheme.lowercaseString?:@""]){decisionHandler(WKNavigationActionPolicyCancel);return;}
    if(!navigationAction.targetFrame){[self.web loadRequest:navigationAction.request];decisionHandler(WKNavigationActionPolicyCancel);return;}
    decisionHandler(WKNavigationActionPolicyAllow);
}
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    if(webView==self.web&&webView.URL&&![webView.URL.absoluteString isEqualToString:@"about:blank"]){self.address.stringValue=webView.URL.absoluteString;self.browserDetail.stringValue=webView.title?:@"Quiet browser";}
}
- (void)webBookmarks:(id)sender{
    NSAlert *alert=[NSAlert new];alert.messageText=@"Bookmarks";NSMutableArray *titles=[NSMutableArray array];for(NSDictionary *bookmark in self.bookmarks)[titles addObject:bookmark[@"title"]];NSPopUpButton *choice=[[NSPopUpButton alloc]initWithFrame:NSMakeRect(0,0,340,32) pullsDown:NO];[choice addItemsWithTitles:titles.count?titles:@[@"No bookmarks yet"]];alert.accessoryView=choice;
    [alert addButtonWithTitle:@"Open"];[alert addButtonWithTitle:@"Add current page"];[alert addButtonWithTitle:@"Cancel"];[alert addButtonWithTitle:@"Remove selected"];
    [alert beginSheetModalForWindow:self.browserWindow completionHandler:^(NSModalResponse response){if(response==NSAlertFirstButtonReturn&&self.bookmarks.count){NSURL *url=[NSURL URLWithString:self.bookmarks[choice.indexOfSelectedItem][@"url"]];if(url)[self.web loadRequest:[NSURLRequest requestWithURL:url]];}else if(response==NSAlertSecondButtonReturn&&self.web.URL.host&&!self.webGate){NSString *url=self.web.URL.absoluteString;BOOL exists=NO;for(NSDictionary *b in self.bookmarks)if([b[@"url"] isEqualToString:url])exists=YES;if(!exists){[self.bookmarks addObject:@{@"title":self.web.title?:self.web.URL.host,@"url":url}];[self save];}}else if(response==NSAlertThirdButtonReturn+1&&self.bookmarks.count){[self.bookmarks removeObjectAtIndex:choice.indexOfSelectedItem];[self save];}}];
}
- (void)saveArticle:(id)sender {
    if(self.webGate||!self.web.URL)return;
    [self.web evaluateJavaScript:@"(()=>({title:document.title||'Saved article',text:(document.querySelector('article')||document.querySelector('main')||document.body).innerText}))()" completionHandler:^(id result,NSError *error){
        if(![result isKindOfClass:NSDictionary.class]||![result[@"text"] length]){Report(self.browserWindow,@"No readable article",@"Open a text article and try again.");return;}
        NSString *identifier=NSUUID.UUID.UUIDString,*name=[identifier stringByAppendingPathExtension:@"txt"],*folder=[self.base stringByAppendingPathComponent:@"Library"];NSError *writeError=nil;
        if(![NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&writeError]||![result[@"text"] writeToFile:[folder stringByAppendingPathComponent:name] atomically:YES encoding:NSUTF8StringEncoding error:&writeError]){Report(self.browserWindow,@"Could not save article",writeError.localizedDescription);return;}
        NSMutableDictionary *record=[@{@"id":identifier,@"title":result[@"title"],@"file":name,@"type":@"txt",@"position":@0,@"highlights":@[]} mutableCopy];[self.items insertObject:record atIndex:0];[self changed];[self openReader:record];
    }];
}
- (void)hideTools{for(NSWindow *window in @[self.libraryWindow?:NSNull.null,self.readerWindow?:NSNull.null,self.writerWindow?:NSNull.null,self.sketchWindow?:NSNull.null,self.browserWindow?:NSNull.null])if([window isKindOfClass:NSWindow.class])[window orderOut:nil];[self save];}
@end
