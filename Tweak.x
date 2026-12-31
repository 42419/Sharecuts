#import <Foundation/Foundation.h>
#include <roothide.h>

// Diagnostic only: record the dialog Apple returns with an HTTP 409 from setup.icloud.com.
// Reads parsed plists only, and does not touch any method that iauth hooks.

static void diagLog(NSString *line) {
    NSString *msg = [NSString stringWithFormat:@"%@ [%@] %@\n", [NSDate date],
                     NSProcessInfo.processInfo.processName, line];
    FILE *f = fopen(jbroot("/tmp/icloud409.log"), "a");
    if (f) {
        fputs(msg.UTF8String, f);
        fclose(f);
    }
    NSLog(@"[icloud409] %@", line);
}

static NSString *redact(id value) {
    NSString *s = [value description];
    for (NSString *pattern in @[@"[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
                                @"\\?[^\\s\"<]+", @"\\+?\\d{7,}"]) {
        s = [s stringByReplacingOccurrencesOfString:pattern withString:@"<redacted>"
                                            options:NSRegularExpressionSearch
                                              range:NSMakeRange(0, s.length)];
    }
    return s;
}

%hook NSPropertyListSerialization
+ (id)propertyListWithData:(NSData *)data options:(NSPropertyListReadOptions)options format:(NSPropertyListFormat *)format error:(NSError **)error {
    id plist = %orig;
    if ([plist isKindOfClass:NSDictionary.class] && plist[@"DialogType"] && plist[@"localizedError"]) {
        diagLog(@"sign-in dialog:");
        for (NSString *key in @[@"DialogType", @"ErrorID", @"Header", @"Body", @"description", @"localizedError",
                                @"DefaultButtonLabel", @"DefaultButtonLink",
                                @"AlternateButtonLabel", @"AlternateButtonLink", @"HelpLink"]) {
            id value = plist[key];
            if (value) diagLog([NSString stringWithFormat:@"  %@: %@", key, redact(value)]);
        }
    }
    return plist;
}
%end

%ctor {
    %init;
    diagLog(@"loaded 0.0.2");
}
