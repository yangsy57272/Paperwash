#import "RuleProtection.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonKeyDerivation.h>

static NSDictionary *KeychainQuery(void){
    return @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,(__bridge id)kSecAttrService:@"Paperwash.RuleProtection.v1",(__bridge id)kSecAttrAccount:@"owner"};
}
static NSError *KeychainError(OSStatus status){
    NSString *message=CFBridgingRelease(SecCopyErrorMessageString(status,NULL));
    return [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:message?:@"The login Keychain is unavailable."}];
}
static NSData *Derive(NSString *passcode,NSData *salt){
    NSData *password=[passcode dataUsingEncoding:NSUTF8StringEncoding];if(!password.length||!salt.length)return nil;NSMutableData *output=[NSMutableData dataWithLength:32];
    int result=CCKeyDerivationPBKDF(kCCPBKDF2,password.bytes,password.length,salt.bytes,salt.length,kCCPRFHmacAlgSHA256,150000,output.mutableBytes,output.length);
    return result==0?output:nil;
}
@interface PWRuleProtection ()
@property NSMutableDictionary *record;
@end
@implementation PWRuleProtection
- (BOOL)enabled{return self.record!=nil;}
- (NSDictionary *)rules{return self.record[@"rules"];}
- (NSDate *)unlockAt{NSTimeInterval value=[self.record[@"unlockAt"] doubleValue];return value?[NSDate dateWithTimeIntervalSince1970:value]:nil;}
- (void)load{
    NSMutableDictionary *query=[KeychainQuery() mutableCopy];query[(__bridge id)kSecReturnData]=@YES;query[(__bridge id)kSecMatchLimit]=(__bridge id)kSecMatchLimitOne;
    CFTypeRef data=NULL;OSStatus result=SecItemCopyMatching((__bridge CFDictionaryRef)query,&data);
    if(result!=errSecSuccess)return;NSData *payload=CFBridgingRelease(data);NSDictionary *record=[NSPropertyListSerialization propertyListWithData:payload options:NSPropertyListImmutable format:NULL error:nil];
    if([record isKindOfClass:NSDictionary.class]&&[record[@"salt"] isKindOfClass:NSData.class]&&[record[@"hash"] isKindOfClass:NSData.class]&&[record[@"rules"] isKindOfClass:NSDictionary.class])self.record=[record mutableCopy];
}
- (BOOL)writeRecord:(NSDictionary *)record error:(NSError **)error{
    NSData *payload=[NSPropertyListSerialization dataWithPropertyList:record format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];if(!payload)return NO;
    NSDictionary *attributes=@{(__bridge id)kSecValueData:payload};OSStatus result=SecItemUpdate((__bridge CFDictionaryRef)KeychainQuery(),(__bridge CFDictionaryRef)attributes);
    if(result==errSecItemNotFound){NSMutableDictionary *query=[KeychainQuery() mutableCopy];[query addEntriesFromDictionary:attributes];result=SecItemAdd((__bridge CFDictionaryRef)query,NULL);}
    if(result!=errSecSuccess){if(error)*error=KeychainError(result);return NO;}self.record=[[NSPropertyListSerialization propertyListWithData:payload options:NSPropertyListImmutable format:NULL error:nil] mutableCopy];return YES;
}
- (BOOL)enableWithPasscode:(NSString *)passcode rules:(NSDictionary *)rules error:(NSError **)error{
    if(passcode.length<6||passcode.length>64){if(error)*error=[NSError errorWithDomain:@"Paperwash" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Use a passcode of 6–64 characters."}];return NO;}
    NSMutableData *salt=[NSMutableData dataWithLength:24];OSStatus status=SecRandomCopyBytes(kSecRandomDefault,salt.length,salt.mutableBytes);if(status!=errSecSuccess){if(error)*error=KeychainError(status);return NO;}
    NSData *hash=Derive(passcode,salt);if(!hash)return NO;
    return [self writeRecord:@{@"salt":salt,@"hash":hash,@"rules":rules?:@{},@"unlockAt":@0} error:error];
}
- (BOOL)verifyPasscode:(NSString *)passcode{
    NSData *expected=self.record[@"hash"],*actual=Derive(passcode,self.record[@"salt"]);if(expected.length!=32||actual.length!=32)return NO;
    const uint8_t *a=actual.bytes,*b=expected.bytes;uint8_t difference=0;for(NSUInteger i=0;i<32;i++)difference|=a[i]^b[i];return difference==0;
}
- (BOOL)updateRules:(NSDictionary *)rules error:(NSError **)error{
    if(!self.enabled||[self.rules isEqual:rules])return YES;NSMutableDictionary *record=[self.record mutableCopy];record[@"rules"]=rules;return [self writeRecord:record error:error];
}
- (BOOL)setUnlockAt:(NSDate *)date error:(NSError **)error{
    if(!self.enabled)return NO;NSMutableDictionary *record=[self.record mutableCopy];record[@"unlockAt"]=@(date.timeIntervalSince1970);return [self writeRecord:record error:error];
}
- (BOOL)disable:(NSError **)error{
    OSStatus status=SecItemDelete((__bridge CFDictionaryRef)KeychainQuery());if(status!=errSecSuccess&&status!=errSecItemNotFound){if(error)*error=KeychainError(status);return NO;}self.record=nil;return YES;
}
@end
