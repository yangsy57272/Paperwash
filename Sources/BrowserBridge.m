#import "BrowserBridge.h"
#import "BrowserID.h"
#import "WorkspaceData.h"

static NSString *PolicyPath(void){return [PWApplicationSupportPath() stringByAppendingPathComponent:@"browser-policy.json"];}
BOOL PWRegisterBrowserHost(NSError **error){
    NSString *directory=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/Google/Chrome/NativeMessagingHosts"];
    if(![[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:error])return NO;
    NSString *host=[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"Contents/MacOS/PaperwashBrowserHost"];
    if(![[NSFileManager defaultManager] isExecutableFileAtPath:host])return NO;
    NSDictionary *manifest=@{@"name":@"local.paperwash.focus",@"description":@"Paperwash workspace policy",@"path":host,@"type":@"stdio",@"allowed_origins":@[[NSString stringWithFormat:@"chrome-extension://%@/",PW_EXTENSION_ID]]};
    NSData *data=[NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:error];
    return data&&[data writeToFile:[directory stringByAppendingPathComponent:@"local.paperwash.focus.json"] options:NSDataWritingAtomic error:error];
}
BOOL PWBrowserConnected(void){
    NSString *file=[PWApplicationSupportPath() stringByAppendingPathComponent:@"browser-heartbeat"];
    NSDictionary *attributes=[[NSFileManager defaultManager] attributesOfItemAtPath:file error:nil];NSDate *date=attributes[NSFileModificationDate];
    return date && -date.timeIntervalSinceNow<8;
}
void PWWriteBrowserPolicy(NSString *workspace,NSInteger mode,NSArray *domains,BOOL active){
    NSString *directory=PWApplicationSupportPath();
    if(![[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil])return;
    NSDictionary *policy=@{@"workspace":workspace?:@"",@"mode":@(mode),@"domains":domains?:@[],@"active":@(active),@"expires":@([NSDate.date timeIntervalSince1970]+10),@"pid":@(NSProcessInfo.processInfo.processIdentifier)};
    NSData *data=[NSJSONSerialization dataWithJSONObject:policy options:0 error:nil];[data writeToFile:PolicyPath() options:NSDataWritingAtomic error:nil];
}
