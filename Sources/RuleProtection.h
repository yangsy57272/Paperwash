#import <Foundation/Foundation.h>

@interface PWRuleProtection : NSObject
@property(nonatomic,readonly) BOOL enabled;
@property(nonatomic,readonly) NSDictionary *rules;
@property(nonatomic,readonly) NSDate *unlockAt;
- (void)load;
- (BOOL)enableWithPasscode:(NSString *)passcode rules:(NSDictionary *)rules error:(NSError **)error;
- (BOOL)verifyPasscode:(NSString *)passcode;
- (BOOL)updateRules:(NSDictionary *)rules error:(NSError **)error;
- (BOOL)setUnlockAt:(NSDate *)date error:(NSError **)error;
- (BOOL)disable:(NSError **)error;
@end
