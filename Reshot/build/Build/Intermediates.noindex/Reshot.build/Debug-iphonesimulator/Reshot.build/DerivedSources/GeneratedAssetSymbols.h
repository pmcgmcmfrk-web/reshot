#import <Foundation/Foundation.h>

#if __has_attribute(swift_private)
#define AC_SWIFT_PRIVATE __attribute__((swift_private))
#else
#define AC_SWIFT_PRIVATE
#endif

/// The resource bundle ID.
static NSString * const ACBundleID AC_SWIFT_PRIVATE = @"com.catalinlupuleti.reshot";

/// The "AccentColor" asset catalog color resource.
static NSString * const ACColorNameAccentColor AC_SWIFT_PRIVATE = @"AccentColor";

/// The "AccentPrimary" asset catalog color resource.
static NSString * const ACColorNameAccentPrimary AC_SWIFT_PRIVATE = @"AccentPrimary";

/// The "AccentSecondary" asset catalog color resource.
static NSString * const ACColorNameAccentSecondary AC_SWIFT_PRIVATE = @"AccentSecondary";

#undef AC_SWIFT_PRIVATE
