#import <Cocoa/Cocoa.h>

BOOL PWRegisterBrowserHost(NSError **error);
void PWRepairBrowserHostRegistrations(void);
BOOL PWBrowserConnected(void);
NSArray<NSDictionary *> *PWChromiumBrowsers(void);
BOOL PWIsSupportedBrowser(NSString *identifier);
NSString *PWBrowserHostName(NSRunningApplication *application, BOOL useAccessibility, BOOL *companionConnected);
void PWWriteBrowserPolicy(NSString *workspace,NSInteger mode,NSArray *domains,BOOL active,NSDictionary *blocked,NSArray *grace,NSString *theme);
