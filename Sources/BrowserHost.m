#import <Foundation/Foundation.h>
#import "BrowserID.h"
#include <poll.h>
#include <signal.h>
#include <unistd.h>
#include <errno.h>
static BOOL WriteAll(int fd,const void *data,size_t size){const uint8_t *bytes=data;while(size){ssize_t n=write(fd,bytes,size);if(n<0&&errno==EINTR)continue;if(n<=0)return NO;bytes+=n;size-=n;}return YES;}
int main(int argc,const char *argv[]){@autoreleasepool{
    NSString *origin=[NSString stringWithFormat:@"chrome-extension://%@/",PW_EXTENSION_ID];
    if(argc<2||![[NSString stringWithUTF8String:argv[1]] isEqualToString:origin])return 1;
    signal(SIGPIPE,SIG_IGN);
    NSString *base=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"Paperwash"];
    NSString *policyPath=[base stringByAppendingPathComponent:@"browser-policy.json"],*heartbeat=[base stringByAppendingPathComponent:@"browser-heartbeat"];
    NSDictionary *last=nil;struct pollfd input={STDIN_FILENO,POLLIN|POLLHUP|POLLERR,0};
    while(1){@autoreleasepool{
        NSData *data=[NSData dataWithContentsOfFile:policyPath];NSDictionary *policy=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        if(![policy isKindOfClass:NSDictionary.class] || [policy[@"expires"] doubleValue]<NSDate.date.timeIntervalSince1970 || [policy[@"pid"] intValue]<=0 || kill([policy[@"pid"] intValue],0)!=0)policy=@{@"active":@NO,@"workspace":@"",@"mode":@0,@"domains":@[]};
        NSDictionary *message=@{@"active":@([policy[@"active"] boolValue]),@"workspace":policy[@"workspace"]?:@"",@"mode":policy[@"mode"]?:@0,@"domains":policy[@"domains"]?:@[]};
        if(![message isEqual:last]){NSData *json=[NSJSONSerialization dataWithJSONObject:message options:0 error:nil];uint32_t length=(uint32_t)json.length;if(!length||!WriteAll(STDOUT_FILENO,&length,sizeof(length))||!WriteAll(STDOUT_FILENO,json.bytes,json.length))break;last=message;}
        [[NSData data] writeToFile:heartbeat options:NSDataWritingAtomic error:nil];
        int result=poll(&input,1,1000);if(result<0&&errno!=EINTR)break;if(result>0&&(input.revents&(POLLHUP|POLLERR)))break;
        if(result>0&&(input.revents&POLLIN)){uint8_t bytes[1024];if(read(STDIN_FILENO,bytes,sizeof(bytes))<=0)break;}
    }}
    return 0;
}}
