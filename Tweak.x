#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <roothide.h>

// Diagnostic only: record the dialog Apple returns with an HTTP 409 from setup.icloud.com.
// No request data, headers or other response fields are written.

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

%hook AAResponse
- (id)initWithHTTPResponse:(NSHTTPURLResponse *)response data:(NSData *)data mediaType:(id)mediaType {
    if ([response isKindOfClass:NSHTTPURLResponse.class] && response.statusCode == 409 &&
        [response.URL.host hasSuffix:@"icloud.com"]) {
        id body = data.length ? [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL] : nil;
        if ([body isKindOfClass:NSDictionary.class]) {
            diagLog([NSString stringWithFormat:@"409 %@", response.URL.path]);
            for (NSString *key in @[@"DialogType", @"ErrorID", @"Header", @"Body", @"description", @"localizedError",
                                    @"DefaultButtonLabel", @"DefaultButtonLink",
                                    @"AlternateButtonLabel", @"AlternateButtonLink", @"HelpLink"]) {
                id value = body[key];
                if (value) diagLog([NSString stringWithFormat:@"  %@: %@", key, redact(value)]);
            }
        } else {
            diagLog([NSString stringWithFormat:@"409 %@ (body is not a plist dictionary)", response.URL.path]);
        }
    }
    return %orig;
}
%end

%ctor {
    dlopen("/System/Library/PrivateFrameworks/AppleAccount.framework/AppleAccount", RTLD_NOW);
    diagLog(objc_getClass("AAResponse") ? @"loaded, AAResponse found" : @"loaded, AAResponse MISSING");
    %init;
}
