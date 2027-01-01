#import "../Sources/DeskTools.m"
static void Check(BOOL pass,NSString *message){if(!pass){NSLog(@"FAIL: %@",message);exit(1);}}
int main(int argc,const char **argv){@autoreleasepool{
    Check(argc==2,@"fixture directory");NSString *fixture=[NSString stringWithUTF8String:argv[1]];
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];[NSApp finishLaunching];
    PWDeskTools *desk=[[PWDeskTools alloc]initWithDirectory:[fixture stringByAppendingPathComponent:@"desk"] demo:NO];
    desk.canOpenTool=^BOOL{return YES;};
    desk.websiteRestriction=^NSDictionary *(NSString *host){return [host isEqual:@"example.invalid"]?@{@"reason":@"Test site blocked"}:nil;};
    // Create a two-page, user-independent PDF fixture.
    NSString *pdfPath=[fixture stringByAppendingPathComponent:@"sample.pdf"];CGContextRef context=CGPDFContextCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:pdfPath],NULL,NULL);
    for(int i=0;i<2;i++){CGPDFContextBeginPage(context,NULL);CGContextSetGrayFillColor(context,.1,1);CGContextFillRect(context,CGRectMake(60,60,80,80));CGPDFContextEndPage(context);}CGPDFContextClose(context);CGContextRelease(context);
    NSDictionary *pdf=[desk importURL:[NSURL fileURLWithPath:pdfPath]];Check(pdf!=nil,@"PDF import");[desk openReader:pdf];Check(desk.pdf.document.pageCount==2,@"PDF reader displays pages");[desk nextPage:nil];[desk pdfPositionChanged:nil];Check([desk.reading[@"position"] integerValue]==1,@"PDF position saved");
    NSDictionary *book=[desk importURL:[NSURL fileURLWithPath:[fixture stringByAppendingPathComponent:@"sample.epub"]]];Check(book!=nil,@"EPUB import");[desk openReader:book];Check(desk.chapters.count==2,@"EPUB spine and extraction");[desk nextPage:nil];Check([desk.reading[@"position"] integerValue]==1,@"EPUB chapter saved");
    NSDictionary *text=[desk importURL:[NSURL fileURLWithPath:[fixture stringByAppendingPathComponent:@"sample.txt"]]];[desk openReader:text];Check([desk.readerText.string isEqual:@"Example reading.\n"],@"plain text reader");
    [desk openWriter];desk.writerText.string=@"# A test note";[desk textDidChange:[NSNotification notificationWithName:NSTextDidChangeNotification object:desk.writerText]];[desk save];Check([desk.writing[@"text"] isEqual:@"# A test note"],@"Markdown autosave");
    [desk openSketch];Check(desk.inkView!=nil,@"sketchbook view");[desk.sketch addObject:@[@[@.1,@.1],@[@.2,@.4]]];[desk save];[desk undoStroke:nil];Check(desk.sketch.count==0,@"sketch undo");
    PWSetInterfaceMode(PWInterfaceDark);[desk refreshTheme];
    Check(PWIsDark()&&[desk.writing[@"text"] isEqual:@"# A test note"],@"theme switch preserves the writer's text");
    NSRect sketchBounds=desk.inkView.bounds;NSBitmapImageRep *darkSketch=[desk.inkView bitmapImageRepForCachingDisplayInRect:sketchBounds];
    [desk.inkView cacheDisplayInRect:sketchBounds toBitmapImageRep:darkSketch];
    Check([[[darkSketch colorAtX:8 y:8] colorUsingColorSpace:NSColorSpace.sRGBColorSpace] redComponent]<.3,@"dark sketch canvas");
    desk.inkView.exporting=YES;[desk.inkView setNeedsDisplay:YES];
    NSBitmapImageRep *lightSketch=[desk.inkView bitmapImageRepForCachingDisplayInRect:sketchBounds];[desk.inkView cacheDisplayInRect:sketchBounds toBitmapImageRep:lightSketch];
    Check([[[lightSketch colorAtX:8 y:8] colorUsingColorSpace:NSColorSpace.sRGBColorSpace] redComponent]>.9,@"sketch exports on light paper in dark mode");
    desk.inkView.exporting=NO;[desk.inkView setNeedsDisplay:YES];
    [desk openBrowser];Check(desk.web!=nil,@"quiet browser opens");[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.8]];[desk.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://example.invalid"]]];
    NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:4];while(!desk.webGate&&deadline.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.1]];
    NSLog(@"Browser URL=%@, loading=%d, gate=%@, host=%@",desk.web.URL,desk.web.loading,desk.webGate,desk.blockedHost);Check([desk.blockedHost isEqual:@"example.invalid"],@"built-in browser prevents navigation to restricted site");
    [desk hideTools];PWDeskTools *again=[[PWDeskTools alloc]initWithDirectory:desk.base demo:NO];Check(again.library.count==3&&[again.notes.firstObject[@"text"] isEqual:@"# A test note"],@"library and notes survive restart");
    NSLog(@"PASS: PDF, EPUB, text, saved positions, writer, sketch, quiet browser shield, local persistence.");return 0;
}}
