#import "BrowserBridge.h"
#import "BrowserID.h"
#import "WorkspaceData.h"
#import <ApplicationServices/ApplicationServices.h>

static NSString *PolicyPath(void){return [PWApplicationSupportPath() stringByAppendingPathComponent:@"browser-policy.json"];}
NSArray<NSDictionary *> *PWChromiumBrowsers(void){
    return @[
        @{@"id":@"com.google.Chrome",@"name":@"Google Chrome",@"directory":@"Google/Chrome",@"page":@"chrome://extensions/"},
        @{@"id":@"com.microsoft.edgemac",@"name":@"Microsoft Edge",@"directory":@"Microsoft Edge",@"page":@"edge://extensions/"},
        @{@"id":@"com.brave.Browser",@"name":@"Brave",@"directory":@"BraveSoftware/Brave-Browser",@"page":@"brave://extensions/"},
        @{@"id":@"company.thebrowser.Browser",@"name":@"Arc",@"directory":@"Arc/User Data",@"page":@"arc://extensions/"},
        @{@"id":@"com.vivaldi.Vivaldi",@"name":@"Vivaldi",@"directory":@"Vivaldi",@"page":@"vivaldi://extensions/"}
    ];
}
BOOL PWIsSupportedBrowser(NSString *identifier){
    if(!identifier)return NO;
    if([@[@"com.apple.Safari",@"com.apple.SafariTechnologyPreview",@"org.mozilla.firefox",@"org.mozilla.firefoxdeveloperedition"] containsObject:identifier])return YES;
    for(NSDictionary *browser in PWChromiumBrowsers())if([browser[@"id"] isEqualToString:identifier])return YES;
    return NO;
}
static NSString *ManifestDirectory(NSDictionary *browser){return [[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support"] stringByAppendingPathComponent:[browser[@"directory"] stringByAppendingPathComponent:@"NativeMessagingHosts"]];}
static BOOL WriteRegistration(NSDictionary *browser,BOOL create,NSError **error){
    NSFileManager *files=NSFileManager.defaultManager;NSString *directory=ManifestDirectory(browser),*file=[directory stringByAppendingPathComponent:@"local.paperwash.focus.json"];
    if(!create&&![files fileExistsAtPath:file])return YES;
    if(![files createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:error])return NO;
    NSString *host=[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"Contents/MacOS/PaperwashBrowserHost"];
    if(![files isExecutableFileAtPath:host])return NO;
    NSDictionary *manifest=@{@"name":@"local.paperwash.focus",@"description":@"Paperwash website limits",@"path":host,@"type":@"stdio",@"allowed_origins":@[[NSString stringWithFormat:@"chrome-extension://%@/",PW_EXTENSION_ID]]};
    NSData *data=[NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:error];
    return data&&[data writeToFile:file options:NSDataWritingAtomic error:error];
}
BOOL PWRegisterBrowserHost(NSError **error){
    NSFileManager *files=NSFileManager.defaultManager;
    if(![files createDirectoryAtPath:PWApplicationSupportPath() withIntermediateDirectories:YES attributes:nil error:error])return NO;
    BOOL found=NO;
    for(NSDictionary *browser in PWChromiumBrowsers()){
        if(![NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:browser[@"id"]])continue;
        found=YES;if(!WriteRegistration(browser,YES,error))return NO;
    }
    return found;
}
void PWRepairBrowserHostRegistrations(void){for(NSDictionary *browser in PWChromiumBrowsers())WriteRegistration(browser,NO,nil);}
static NSDictionary *ActivityForProcess(pid_t pid){
    NSString *path=[PWApplicationSupportPath() stringByAppendingPathComponent:[NSString stringWithFormat:@"browser-active-%d.json",pid]];
    NSData *data=[NSData dataWithContentsOfFile:path];NSDictionary *record=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
    if(![record isKindOfClass:NSDictionary.class]||[record[@"expires"] doubleValue]<NSDate.date.timeIntervalSince1970)return nil;
    return record;
}
BOOL PWBrowserConnected(void){
    NSString *path=[PWApplicationSupportPath() stringByAppendingPathComponent:@"browser-heartbeat"];
    NSDate *date=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil][NSFileModificationDate];
    return date&&-date.timeIntervalSinceNow<6;
}

static NSString *HostOfValue(id value){
    NSURL *url=[value isKindOfClass:NSURL.class]?value:([value isKindOfClass:NSString.class]?[NSURL URLWithString:value]:nil);
    if(!url.host.length&&[value isKindOfClass:NSString.class]&&![value containsString:@" "]&&![value containsString:@"://"])url=[NSURL URLWithString:[@"https://" stringByAppendingString:value]];
    NSString *scheme=url.scheme.lowercaseString;if(![scheme isEqualToString:@"http"]&&![scheme isEqualToString:@"https"])return nil;
    return url.host.lowercaseString;
}
static id AXValueFor(AXUIElementRef element,CFStringRef attribute){
    CFTypeRef value=NULL;if(!element||AXUIElementCopyAttributeValue(element,attribute,&value)!=kAXErrorSuccess)return nil;return CFBridgingRelease(value);
}
static NSString *ToolbarHost(AXUIElementRef element,NSInteger depth,NSInteger *budget){
    if(!element||depth<0||(*budget)--<=0)return nil;
    NSString *role=AXValueFor(element,kAXRoleAttribute);
    if([role isEqualToString:@"AXWebArea"]||[role isEqualToString:(__bridge NSString *)kAXScrollAreaRole])return nil;
    if([role isEqualToString:(__bridge NSString *)kAXTextFieldRole]||[role isEqualToString:(__bridge NSString *)kAXComboBoxRole]){
        NSString *name=[NSString stringWithFormat:@"%@ %@ %@",AXValueFor(element,kAXIdentifierAttribute)?:@"",AXValueFor(element,kAXDescriptionAttribute)?:@"",AXValueFor(element,kAXTitleAttribute)?:@""].lowercaseString;
        if([name containsString:@"address"]||[name containsString:@"url"]||[name containsString:@"location"]||[name containsString:@"omnibox"]){
            NSString *host=HostOfValue(AXValueFor(element,kAXValueAttribute));if(host)return host;
        }
    }
    for(id child in AXValueFor(element,kAXChildrenAttribute)){NSString *host=ToolbarHost((__bridge AXUIElementRef)child,depth-1,budget);if(host)return host;}
    return nil;
}
NSString *PWBrowserHostName(NSRunningApplication *application,BOOL useAccessibility,BOOL *companionConnected){
    if(companionConnected)*companionConnected=NO;
    if(!PWIsSupportedBrowser(application.bundleIdentifier))return nil;
    NSDictionary *record=ActivityForProcess(application.processIdentifier);
    if(record){if(companionConnected)*companionConnected=YES;return [record[@"focused"] boolValue]?[record[@"host"] lowercaseString]:nil;}
    if(!useAccessibility||!AXIsProcessTrusted())return nil;
    AXUIElementRef app=AXUIElementCreateApplication(application.processIdentifier);AXUIElementSetMessagingTimeout(app,.12);
    id window=AXValueFor(app,kAXFocusedWindowAttribute);NSString *host=nil;if(window){AXUIElementRef el=(__bridge AXUIElementRef)window;host=HostOfValue(AXValueFor(el,kAXDocumentAttribute));if(!host){NSInteger budget=70;host=ToolbarHost(el,7,&budget);}}
    CFRelease(app);return host;
}
void PWWriteBrowserPolicy(NSString *workspace,NSInteger mode,NSArray *domains,BOOL active,NSDictionary *blocked,NSArray *grace,NSString *theme){
    NSString *directory=PWApplicationSupportPath();
    if(![NSFileManager.defaultManager createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil])return;
    NSDictionary *policy=@{@"workspace":workspace?:@"",@"mode":@(mode),@"domains":domains?:@[],@"active":@(active),@"blocked":blocked?:@{},@"grace":grace?:@[],@"theme":theme?:@"system",@"expires":@([NSDate.date timeIntervalSince1970]+12),@"pid":@(NSProcessInfo.processInfo.processIdentifier)};
    NSData *data=[NSJSONSerialization dataWithJSONObject:policy options:0 error:nil];[data writeToFile:PolicyPath() options:NSDataWritingAtomic error:nil];
}
