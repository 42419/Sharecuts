// Temporary diagnostic: records the dialog text of a 409 from setup.icloud.com.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <roothide.h>

static void DiagLog(NSString *line) {
    NSLog(@"[icloud409] %@", line);
    NSString *path = jbroot(@"/tmp/icloud409.log");
    FILE *f = fopen(path.fileSystemRepresentation, "a");
    if (!f) return;
    fprintf(f, "%s [%s] %s\n", NSDate.date.description.UTF8String,
            NSProcessInfo.processInfo.processName.UTF8String, line.UTF8String);
    fclose(f);
}

// Strips e-mail addresses and URL query strings.
static NSString *Redact(id value) {
    NSString *s = [value description];
    s = [s stringByReplacingOccurrencesOfString:@"[A-Z0-9._%+-]+@[A-Z0-9.-]+" withString:@"<email>"
            options:NSRegularExpressionSearch | NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
    return [s stringByReplacingOccurrencesOfString:@"\\?[^\\s\"<]+=[^\\s\"<]*" withString:@"?<redacted>"
            options:NSRegularExpressionSearch range:NSMakeRange(0, s.length)];
}

%hook AAResponse
- (id)initWithHTTPResponse:(id)response data:(id)data mediaType:(id)mediaType {
    if ([response isKindOfClass:[NSHTTPURLResponse class]] && [data isKindOfClass:[NSData class]]) {
        NSHTTPURLResponse *http = response;
        if (http.statusCode == 409 && [http.URL.host isEqualToString:@"setup.icloud.com"]) {
            id body = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
            if (!body) body = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            DiagLog([NSString stringWithFormat:@"409 %@", http.URL.path]);
            if ([body isKindOfClass:[NSDictionary class]]) {
                for (NSString *key in @[@"DialogType", @"ErrorID", @"Header", @"Body", @"description",
                                        @"localizedError", @"DefaultButtonLabel", @"DefaultButtonLink",
                                        @"AlternateButtonLabel", @"AlternateButtonLink", @"HelpLink"]) {
                    if (body[key]) DiagLog([NSString stringWithFormat:@"%@ = %@", key, Redact(body[key])]);
                }
            } else {
                DiagLog(@"body is not a plist or JSON dictionary");
            }
        }
    }
    return %orig;
}
%end

%ctor {
    // Load the class first, otherwise the hook can silently miss it.
    dlopen("/System/Library/PrivateFrameworks/AppleAccount.framework/AppleAccount", RTLD_NOW);
    %init;
    DiagLog([NSString stringWithFormat:@"loaded, AAResponse=%d", objc_getClass("AAResponse") != Nil]);
}
