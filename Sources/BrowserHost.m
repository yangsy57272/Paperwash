#import <Cocoa/Cocoa.h>
#import "BrowserID.h"
#include <poll.h>
#include <signal.h>
#include <unistd.h>
#include <errno.h>
#include <libproc.h>

static BOOL WriteAll(int fd,const void *data,size_t size){const uint8_t *bytes=data;while(size){ssize_t n=write(fd,bytes,size);if(n<0&&errno==EINTR)continue;if(n<=0)return NO;bytes+=n;size-=n;}return YES;}
static pid_t BrowserPID(void){
    pid_t pid=getppid();
    for(NSInteger i=0;i<12&&pid>1;i++){
        NSRunningApplication *app=[NSRunningApplication runningApplicationWithProcessIdentifier:pid];
        if(app.bundleIdentifier.length&&app.activationPolicy==NSApplicationActivationPolicyRegular)return pid;
        struct proc_bsdinfo info={0};if(proc_pidinfo(pid,PROC_PIDTBSDINFO,0,&info,sizeof(info))!=sizeof(info)||info.pbi_ppid==pid)break;pid=info.pbi_ppid;
    }
    return getppid();
}
static void ReceiveActivity(NSData *data,NSString *path){
    NSDictionary *message=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];if(![message isKindOfClass:NSDictionary.class]||![message[@"type"] isEqual:@"active"])return;
    NSString *host=[message[@"host"] isKindOfClass:NSString.class]?[message[@"host"] lowercaseString]:@"";
    if(host.length>253||[host rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789.-"] invertedSet]].location!=NSNotFound)host=@"";
    NSDictionary *record=@{@"host":host,@"focused":@([message[@"focused"] boolValue]),@"expires":@(NSDate.date.timeIntervalSince1970+7)};
    NSData *json=[NSJSONSerialization dataWithJSONObject:record options:0 error:nil];[json writeToFile:path options:NSDataWritingAtomic error:nil];
}
int main(int argc,const char *argv[]){@autoreleasepool{
    NSString *origin=[NSString stringWithFormat:@"chrome-extension://%@/",PW_EXTENSION_ID];
    if(argc<2||![[NSString stringWithUTF8String:argv[1]] isEqualToString:origin])return 1;
    signal(SIGPIPE,SIG_IGN);
    NSString *base=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"Paperwash"];
    NSString *policyPath=[base stringByAppendingPathComponent:@"browser-policy.json"],*heartbeat=[base stringByAppendingPathComponent:@"browser-heartbeat"];
    NSString *activity=[base stringByAppendingPathComponent:[NSString stringWithFormat:@"browser-active-%d.json",BrowserPID()]];
    NSMutableData *inputBuffer=[NSMutableData data];NSDictionary *last=nil;struct pollfd input={STDIN_FILENO,POLLIN|POLLHUP|POLLERR,0};
    BOOL valid=YES;
    while(valid){@autoreleasepool{
        NSData *data=[NSData dataWithContentsOfFile:policyPath];NSDictionary *policy=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        if(![policy isKindOfClass:NSDictionary.class]||[policy[@"expires"] doubleValue]<NSDate.date.timeIntervalSince1970||[policy[@"pid"] intValue]<=0||kill([policy[@"pid"] intValue],0)!=0)policy=@{};
        NSDictionary *message=@{@"active":@([policy[@"active"] boolValue]),@"workspace":policy[@"workspace"]?:@"",@"mode":policy[@"mode"]?:@0,@"domains":policy[@"domains"]?:@[],@"blocked":policy[@"blocked"]?:@{},@"grace":policy[@"grace"]?:@[],@"theme":policy[@"theme"]?:@"system"};
        if(![message isEqual:last]){NSData *json=[NSJSONSerialization dataWithJSONObject:message options:0 error:nil];uint32_t length=(uint32_t)json.length;if(!length||!WriteAll(STDOUT_FILENO,&length,sizeof(length))||!WriteAll(STDOUT_FILENO,json.bytes,json.length))break;last=message;}
        [[NSData data] writeToFile:heartbeat options:NSDataWritingAtomic error:nil];
        int result=poll(&input,1,1000);if(result<0&&errno!=EINTR)break;if(result>0&&(input.revents&(POLLHUP|POLLERR)))break;
        if(result>0&&(input.revents&POLLIN)){uint8_t bytes[4096];ssize_t count=read(STDIN_FILENO,bytes,sizeof(bytes));if(count<=0)break;[inputBuffer appendBytes:bytes length:count];
            while(inputBuffer.length>=4){uint32_t length;memcpy(&length,inputBuffer.bytes,4);if(length>65536||!length){valid=NO;break;}if(inputBuffer.length<length+4)break;
                ReceiveActivity([inputBuffer subdataWithRange:NSMakeRange(4,length)],activity);[inputBuffer replaceBytesInRange:NSMakeRange(0,length+4) withBytes:NULL length:0];
            }
        }
    }}
    return 0;
}}
