// BLAKE3 backup API helpers: hash vectors, JSON quoting, path and exclude rules.
#import "../WQWebBackupSupport.h"
#include <stdio.h>
#include <stdlib.h>

static void check(BOOL ok, NSString *name)
{
    if (!ok) { fprintf(stderr, "FAIL: %s\n", name.UTF8String); exit(1); }
    printf("PASS: %s\n", name.UTF8String);
}

static NSString *blake3Pattern(size_t length)
{
    uint8_t *bytes = malloc(length ? length : 1);
    if (!bytes) exit(2);
    for (size_t i = 0; i < length; i++) bytes[i] = (uint8_t)(i % 251);
    NSString *hash = WQBackupBlake3Hex(bytes, length);
    free(bytes);
    return hash;
}

int main(void)
{
    @autoreleasepool {
        // Official BLAKE3 test vectors (input bytes i % 251).
        check([WQBackupHex("\x00\x0f\xa0\xff", 4) isEqualToString:@"000fa0ff"], @"raw hex formatting");
        check([blake3Pattern(0) isEqualToString:@"af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262"], @"BLAKE3 empty");
        check([blake3Pattern(1) isEqualToString:@"2d3adedff11b61f14c886e35afa036736dcd87a74d27b5c1510225d0f592e213"], @"BLAKE3 1 byte");
        check([blake3Pattern(63) isEqualToString:@"e9bc37a594daad83be9470df7f7b3798297c3d834ce80ba85d6e207627b7db7b"], @"BLAKE3 63 bytes");
        check([blake3Pattern(64) isEqualToString:@"4eed7141ea4a5cd4b788606bd23f46e212af9cacebacdc7d1f4c6dc7f2511b98"], @"BLAKE3 64 bytes");
        check([blake3Pattern(65) isEqualToString:@"de1e5fa0be70df6d2be8fffd0e99ceaa8eb6e8c93a63f2d8d1c30ecb6b263dee"], @"BLAKE3 65 bytes");
        check([blake3Pattern(1024) isEqualToString:@"42214739f095a406f3fc83deb889744ac00df831c10daa55189b5d121c855af7"], @"BLAKE3 1024 bytes");
        check([blake3Pattern(1025) isEqualToString:@"d00278ae47eb27b34faecf67b4fe263f82d5412916c1ffd97c8cb7fb814b8444"], @"BLAKE3 1025 bytes");
        check([blake3Pattern(4096) isEqualToString:@"015094013f57a5277b59d8475c0501042c0b642e531b0a1c8f58d2163229e969"], @"BLAKE3 4096 bytes");
        check([WQBackupBlake3Hex("abc", 3) isEqualToString:@"6437b3ac38465133ffb63b75273a8db548c558465d79db03fd359c6cd5bd9d85"], @"BLAKE3 abc");

        // JSON quoting: every filename must survive a round trip through JSON.
        NSArray<NSString *> *names = @[@"plain", @"a\"b\\c", @"line\nfeed\ttab", @"é😀中文", @"\x01\x1f", @" "];
        for (NSString *name in names) {
            NSString *json = WQBackupJSONString(name);
            NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
            NSString *decoded = data ? [[NSString alloc] initWithData:[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]
                                                             encoding:NSUTF8StringEncoding] : nil;
            check(decoded && [decoded isEqualToString:name], [@"JSON round trip: " stringByAppendingString:name]);
        }
        check([WQBackupJSONString(@"\x01") isEqualToString:@"\"\\u0001\""], @"control byte is escaped as JSON unicode");
        check([[WQBackupJSONString(@"a\nb") dataUsingEncoding:NSUTF8StringEncoding] length] == 6, @"newline uses the two-byte escape");

        // Relative API paths.
        for (NSString *good in @[@"tmp", @"Library/Caches", @"a b/c", @"é/😀", @"back\\slash/file", @".hidden", @"..a/b.."])
            check(WQBackupValidRelativePath(good), [@"valid path: " stringByAppendingString:good]);
        for (NSString *bad in @[@"", @"/tmp", @"tmp/", @"a//b", @"a/./b", @"a/../b", @".wq-upload-1", @"a/.wq-upload-x"])
            check(!WQBackupValidRelativePath(bad), [@"refused path: " stringByAppendingString:bad]);
        check(!WQBackupValidRelativePath([NSString stringWithFormat:@"a%cb", 0]), @"NUL in a path is refused");

        // Exclude normalization and prefix matching.
        NSString *error = nil;
        NSArray<NSString *> *excludes = WQBackupNormalizedExcludes(@[@"tmp/", @"Library/Caches", @"tmp", @"a//b"], &error);
        check(excludes == nil && error.length, @"an empty exclude component is refused");
        excludes = WQBackupNormalizedExcludes(@[@"tmp/", @"Library/Caches", @"tmp"], &error);
        check([excludes isEqualToArray:(@[@"tmp", @"Library/Caches"])], @"excludes are normalized and deduplicated");
        check(WQBackupPathExcluded(@"tmp", excludes) && WQBackupPathExcluded(@"tmp/a/b", excludes) &&
              WQBackupPathExcluded(@"Library/Caches/x", excludes), @"excluded paths and descendants match");
        check(!WQBackupPathExcluded(@"tmpx", excludes) && !WQBackupPathExcluded(@"Library/Cache", excludes), @"prefixes stop at a path component");
        check(WQBackupValidExclude(@"Library/Caches/") && !WQBackupValidExclude(@"/Library"), @"exclude validation");
        puts("All backup helper tests passed.");
    }
    return 0;
}
