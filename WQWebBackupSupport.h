//
//  WQWebBackupSupport.h
//  WQ Files
//
//  Pure helpers for the BLAKE3 backup API (/api/v1/scan and /api/v1/stream).
//  Kept free of UIKit and socket code so the host tests can exercise them.
//

#ifndef WQWebBackupSupport_h
#define WQWebBackupSupport_h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Raw bytes as lowercase hex.
NSString *WQBackupHex(const void *bytes, size_t length);

// BLAKE3 of `bytes`, as 64 lowercase hex characters.
NSString *WQBackupBlake3Hex(const void *bytes, size_t length);

// A JSON string literal, including the surrounding double quotes.
NSString *WQBackupJSONString(NSString *string);

// A path sent through the JSON API: relative, slash-separated, no empty
// components, no "."/"..", no NUL. Server-side ".wq-upload-*" staging names
// are not part of a backup. A backslash is an ordinary filename character on
// iOS and is allowed here.
BOOL WQBackupValidRelativePath(NSString *path);

// Excludes are literal relative paths. A trailing slash is accepted and
// removed by WQBackupNormalizedExcludes.
BOOL WQBackupValidExclude(NSString *exclude);
NSArray<NSString *> * _Nullable WQBackupNormalizedExcludes(NSArray *input,
                                                            NSString *_Nullable *_Nullable errorMessage);

// YES when path is an exclude itself or lies below an excluded directory.
BOOL WQBackupPathExcluded(NSString *path, NSArray<NSString *> *excludes);

NS_ASSUME_NONNULL_END

#endif
