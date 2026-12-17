//
//  WQWebBackupSupport.m
//  WQ Files
//

#import "WQWebBackupSupport.h"
#import <blake3.h>
#include <stdlib.h>

static const char kWQBackupHex[] = "0123456789abcdef";

NSString *WQBackupHex(const void *bytes, size_t length)
{
    const uint8_t *input = bytes;
    char *hex = malloc(length * 2 + 1);
    if (!hex) return @"";
    for (size_t i = 0; i < length; i++) {
        hex[i * 2] = kWQBackupHex[input[i] >> 4];
        hex[i * 2 + 1] = kWQBackupHex[input[i] & 0x0f];
    }
    hex[length * 2] = '\0';
    NSString *result = [[NSString alloc] initWithBytesNoCopy:hex length:length * 2 encoding:NSASCIIStringEncoding freeWhenDone:YES];
    return result ?: @"";
}

NSString *WQBackupBlake3Hex(const void *bytes, size_t length)
{
    blake3_hasher hasher;
    uint8_t digest[BLAKE3_OUT_LEN];
    blake3_hasher_init(&hasher);
    if (length) blake3_hasher_update(&hasher, bytes, length);
    blake3_hasher_finalize(&hasher, digest, sizeof digest);
    return WQBackupHex(digest, sizeof digest);
}

// Splits a path into its slash-separated components and validates them. The
// string itself is UTF-16 (NSString), while the filesystem layer is UTF-8;
// keeping this test independent of sockets makes the failure modes explicit.
static BOOL WQBackupValidComponents(NSString *path, BOOL allowTrailingSlash)
{
    if (!path.length) return NO;
    if ([path hasPrefix:@"/"]) return NO;
    for (NSUInteger i = 0; i < path.length; i++) {
        if ([path characterAtIndex:i] == 0) return NO;
    }
    NSString *trimmed = path;
    if (allowTrailingSlash) {
        while (trimmed.length > 1 && [trimmed hasSuffix:@"/"]) {
            trimmed = [trimmed substringToIndex:trimmed.length - 1];
        }
    }
    if (!trimmed.length || [trimmed hasSuffix:@"/"]) return NO;
    for (NSString *component in [trimmed componentsSeparatedByString:@"/"]) {
        if (!component.length || [component isEqualToString:@"."] || [component isEqualToString:@".."] ||
            [component hasPrefix:@".wq-upload-"]) return NO;
    }
    return YES;
}

BOOL WQBackupValidRelativePath(NSString *path)
{
    return WQBackupValidComponents(path, NO);
}

BOOL WQBackupValidExclude(NSString *exclude)
{
    return WQBackupValidComponents(exclude, YES);
}

NSArray<NSString *> *WQBackupNormalizedExcludes(NSArray *input, NSString **errorMessage)
{
    if (!input) return @[];
    if (![input isKindOfClass:[NSArray class]]) {
        if (errorMessage) *errorMessage = @"exclude is not an array";
        return nil;
    }
    NSMutableArray<NSString *> *out = [NSMutableArray new];
    NSMutableSet<NSString *> *seen = [NSMutableSet new];
    for (id item in input) {
        if (![item isKindOfClass:[NSString class]] || !WQBackupValidExclude(item)) {
            if (errorMessage) *errorMessage = @"invalid exclude path";
            return nil;
        }
        NSString *value = [(NSString *)item copy];
        while (value.length > 1 && [value hasSuffix:@"/"]) value = [value substringToIndex:value.length - 1];
        if (![seen containsObject:value]) {
            [seen addObject:value];
            [out addObject:value];
        }
    }
    return out;
}

BOOL WQBackupPathExcluded(NSString *path, NSArray<NSString *> *excludes)
{
    for (NSString *exclude in excludes) {
        if ([path isEqualToString:exclude] || [path hasPrefix:[exclude stringByAppendingString:@"/"]]) return YES;
    }
    return NO;
}

NSString *WQBackupJSONString(NSString *string)
{
    NSData *utf8 = [string dataUsingEncoding:NSUTF8StringEncoding];
    if (!utf8) utf8 = [string dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES];
    if (!utf8) return @"\"\"";
    const uint8_t *bytes = utf8.bytes;
    NSMutableData *out = [NSMutableData dataWithCapacity:utf8.length + 8];
    uint8_t quote = '"';
    [out appendBytes:&quote length:1];
    for (NSUInteger i = 0; i < utf8.length; i++) {
        uint8_t c = bytes[i];
        switch (c) {
            case '"': [out appendBytes:"\\\"" length:2]; break;
            case '\\': [out appendBytes:"\\\\" length:2]; break;
            case '\b': [out appendBytes:"\\b" length:2]; break;
            case '\f': [out appendBytes:"\\f" length:2]; break;
            case '\n': [out appendBytes:"\\n" length:2]; break;
            case '\r': [out appendBytes:"\\r" length:2]; break;
            case '\t': [out appendBytes:"\\t" length:2]; break;
            default:
                if (c < 0x20) {
                    char escaped[7];
                    escaped[0] = '\\';
                    escaped[1] = 'u';
                    escaped[2] = '0';
                    escaped[3] = '0';
                    escaped[4] = kWQBackupHex[c >> 4];
                    escaped[5] = kWQBackupHex[c & 0x0f];
                    escaped[6] = '\0';
                    [out appendBytes:escaped length:6];
                } else {
                    [out appendBytes:&c length:1];
                }
                break;
        }
    }
    [out appendBytes:&quote length:1];
    return [[NSString alloc] initWithData:out encoding:NSUTF8StringEncoding] ?: @"\"\"";
}
