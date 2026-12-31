#import "DisplayExtras.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
#import <dlfcn.h>
#import <objc/message.h>

NSArray<NSString *> *PWToneNames(void){return @[@"Paper",@"True color",@"Dusk",@"Amber",@"Ember",@"Red"];}
NSArray<NSString *> *PWToneIDs(void){return @[@"paper",@"color",@"dusk",@"amber",@"ember",@"red"];}
NSString *PWToneName(NSString *identifier){NSUInteger i=[PWToneIDs() indexOfObject:identifier?:@""];return i==NSNotFound?@"Custom":PWToneNames()[i];}
NSDictionary *PWToneAppearance(NSString *identifier){
    NSInteger index=[PWToneIDs() indexOfObject:identifier?:@""];
    // The color coefficients multiply the native transfer curves; they do not change document pixels.
    NSArray *tones=@[
        @[@1,@0.00,@.18,@.22,@.07,@0,@0],
        @[@0,@0,@0,@0,@0,@0,@0],
        @[@1,@.28,@.16,@.20,@.11,@.06,@.22],
        @[@1,@.52,@.13,@.13,@.22,@.12,@.64],
        @[@1,@.75,@.05,@.06,@.35,@.50,@.93],
        @[@1,@1,@0,@0,@.47,@.94,@1]
    ];
    NSArray *v=tones[index>=0 && index<(NSInteger)tones.count?index:0];
    return @{@"desaturate":v[0],@"warmth":v[1],@"matte":v[2],@"grain":v[3],@"dim":v[4],@"greenCut":v[5],@"blueCut":v[6],@"preset":@-1};
}
NSDictionary *PWDefaultToneSchedule(void){return @{@"enabled":@NO,@"day":@"07:00",@"evening":@"18:00",@"night":@"22:00",@"dayMode":@"paper",@"eveningMode":@"amber",@"nightMode":@"ember"};}
static NSInteger MinuteOfDay(NSString *text){if(text.length!=5||[text characterAtIndex:2]!=':')return -1;NSInteger hour=[[text substringToIndex:2] integerValue],min=[[text substringFromIndex:3] integerValue];for(NSUInteger i=0;i<5;i++){if(i!=2&&([text characterAtIndex:i]<'0'||[text characterAtIndex:i]>'9'))return -1;}return hour<24&&min<60?60*hour+min:-1;}
NSDictionary *PWToneSchedulePeriod(NSDictionary *schedule,NSDate *date){
    if(![schedule[@"enabled"] boolValue])return nil;
    NSInteger day=MinuteOfDay(schedule[@"day"]),evening=MinuteOfDay(schedule[@"evening"]),night=MinuteOfDay(schedule[@"night"]);
    if(day<0||evening<=day||night<=evening)return nil;
    NSDateComponents *components=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:date];NSInteger minute=components.hour*60+components.minute;
    NSString *period=minute>=day&&minute<evening?@"day":minute>=evening&&minute<night?@"evening":@"night";
    NSString *mode=schedule[[period stringByAppendingString:@"Mode"]];if(![PWToneIDs() containsObject:mode?:@""])mode=@"paper";
    return @{@"period":period,@"mode":mode};
}

typedef int (*BrightnessGetter)(CGDirectDisplayID,float *);
typedef int (*BrightnessSetter)(CGDirectDisplayID,float);
typedef bool (*BrightnessCapable)(CGDirectDisplayID);
static void *DisplayServices(void){static void *handle;static dispatch_once_t once;dispatch_once(&once,^{handle=dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",RTLD_LAZY|RTLD_LOCAL);});return handle;}
BOOL PWReadBrightness(CGDirectDisplayID display,float *brightness){
    void *handle=DisplayServices();if(!handle||!brightness)return NO;
    BrightnessGetter get=(BrightnessGetter)dlsym(handle,"DisplayServicesGetBrightness");BrightnessSetter set=(BrightnessSetter)dlsym(handle,"DisplayServicesSetBrightness");BrightnessCapable can=(BrightnessCapable)dlsym(handle,"DisplayServicesCanChangeBrightness");
    return get&&set&&(!can||can(display))&&get(display,brightness)==0&&isfinite(*brightness)&&*brightness>=0&&*brightness<=1;
}
BOOL PWSetBrightness(CGDirectDisplayID display,float brightness){
    if(!CGDisplayIsOnline(display))return YES;void *handle=DisplayServices();BrightnessSetter set=handle?(BrightnessSetter)dlsym(handle,"DisplayServicesSetBrightness"):NULL;return set&&set(display,fmaxf(0,fminf(1,brightness)))==0;
}
BOOL PWOnACPower(void){CFTypeRef info=IOPSCopyPowerSourcesInfo();if(!info)return YES;CFStringRef source=IOPSGetProvidingPowerSourceType(info);BOOL onAC=source&&CFEqual(source,CFSTR(kIOPSACPowerValue));CFRelease(info);return onAC;}
NSArray<NSDictionary *> *PWCaptureDithering(void){
    NSMutableArray *entries=[NSMutableArray array];io_iterator_t iterator=0;
    if(IOServiceGetMatchingServices(kIOMasterPortDefault,IOServiceMatching("IOMobileFramebuffer"),&iterator)!=KERN_SUCCESS)return entries;
    io_service_t service;while((service=IOIteratorNext(iterator))){
        CFTypeRef value=IORegistryEntryCreateCFProperty(service,CFSTR("enableDither"),kCFAllocatorDefault,0);uint64_t identifier=0;
        if(value&&CFGetTypeID(value)==CFBooleanGetTypeID()&&IORegistryEntryGetRegistryEntryID(service,&identifier)==KERN_SUCCESS)[entries addObject:@{@"id":@(identifier),@"enabled":@((BOOL)CFBooleanGetValue(value))}];
        if(value)CFRelease(value);IOObjectRelease(service);
    }
    IOObjectRelease(iterator);return entries;
}
BOOL PWApplyDithering(NSArray<NSDictionary *> *entries,BOOL disable){
    if(!entries.count)return NO;BOOL all=YES;
    for(NSDictionary *entry in entries){io_service_t service=IOServiceGetMatchingService(kIOMasterPortDefault,IORegistryEntryIDMatching([entry[@"id"] unsignedLongLongValue]));if(!service){if(disable)all=NO;continue;}
        BOOL desired=disable?NO:[entry[@"enabled"] boolValue];CFTypeRef current=IORegistryEntryCreateCFProperty(service,CFSTR("enableDither"),kCFAllocatorDefault,0);
        if(!current||CFGetTypeID(current)!=CFBooleanGetTypeID()||CFBooleanGetValue(current)!=desired){kern_return_t result=IORegistryEntrySetCFProperty(service,CFSTR("enableDither"),desired?kCFBooleanTrue:kCFBooleanFalse);all &= result==KERN_SUCCESS;}
        if(current)CFRelease(current);CFTypeRef after=IORegistryEntryCreateCFProperty(service,CFSTR("enableDither"),kCFAllocatorDefault,0);all &= after&&CFGetTypeID(after)==CFBooleanGetTypeID()&&CFBooleanGetValue(after)==desired;if(after)CFRelease(after);IOObjectRelease(service);
    }
    return all;
}
NSDictionary *PWCaptureFontSmoothing(void){CFPropertyListRef value=CFPreferencesCopyValue(CFSTR("AppleFontSmoothing"),kCFPreferencesAnyApplication,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);return value?@{@"present":@YES,@"value":CFBridgingRelease(value)}:@{@"present":@NO};}
BOOL PWApplyFontSmoothing(NSDictionary *snapshot,BOOL crisp){CFPropertyListRef value=crisp?(__bridge CFNumberRef)@0:([snapshot[@"present"] boolValue]?(__bridge CFPropertyListRef)snapshot[@"value"]:NULL);CFPreferencesSetValue(CFSTR("AppleFontSmoothing"),value,kCFPreferencesAnyApplication,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);return CFPreferencesSynchronize(kCFPreferencesAnyApplication,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);}
static id LoginService(void){static void *handle;static dispatch_once_t once;dispatch_once(&once,^{handle=dlopen("/System/Library/Frameworks/ServiceManagement.framework/ServiceManagement",RTLD_LAZY|RTLD_LOCAL);});Class cls=NSClassFromString(@"SMAppService");SEL selector=NSSelectorFromString(@"mainAppService");return handle&&[cls respondsToSelector:selector]?((id(*)(id,SEL))objc_msgSend)(cls,selector):nil;}
BOOL PWLoginItemAvailable(void){return LoginService()!=nil;}
BOOL PWLoginItemEnabled(void){id service=LoginService();SEL selector=NSSelectorFromString(@"status");if(![service respondsToSelector:selector])return NO;NSInteger status=((NSInteger(*)(id,SEL))objc_msgSend)(service,selector);return status==1||status==2;}
BOOL PWSetLoginItem(BOOL enabled,NSError **error){id service=LoginService();SEL selector=NSSelectorFromString(enabled?@"registerAndReturnError:":@"unregisterAndReturnError:");if(![service respondsToSelector:selector])return NO;return ((BOOL(*)(id,SEL,NSError *__autoreleasing *))objc_msgSend)(service,selector,error);}
