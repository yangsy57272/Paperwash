#import <Foundation/Foundation.h>
BOOL PWRegisterBrowserHost(NSError **error);
BOOL PWBrowserConnected(void);
void PWWriteBrowserPolicy(NSString *workspace,NSInteger mode,NSArray *domains,BOOL active);
