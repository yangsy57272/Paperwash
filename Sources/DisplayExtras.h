#import <Cocoa/Cocoa.h>

NSArray<NSString *> *PWToneNames(void);
NSArray<NSString *> *PWToneIDs(void);
NSString *PWToneName(NSString *identifier);
NSDictionary *PWToneAppearance(NSString *identifier);
NSDictionary *PWDefaultToneSchedule(void);
NSDictionary *PWToneSchedulePeriod(NSDictionary *schedule, NSDate *date);
BOOL PWReadBrightness(CGDirectDisplayID display, float *brightness);
BOOL PWSetBrightness(CGDirectDisplayID display, float brightness);
BOOL PWOnACPower(void);
NSArray<NSDictionary *> *PWCaptureDithering(void);
BOOL PWApplyDithering(NSArray<NSDictionary *> *entries, BOOL disable);
NSDictionary *PWCaptureFontSmoothing(void);
BOOL PWApplyFontSmoothing(NSDictionary *snapshot, BOOL crisp);
BOOL PWLoginItemAvailable(void);
BOOL PWLoginItemEnabled(void);
BOOL PWSetLoginItem(BOOL enabled, NSError **error);
