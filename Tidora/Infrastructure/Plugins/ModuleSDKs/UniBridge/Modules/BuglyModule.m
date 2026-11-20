#import "BuglyModule.h"
#import "Tidora-Swift.h"

@implementation BuglyModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(init:callback:))
WX_EXPORT_METHOD(@selector(crashTest))
WX_EXPORT_METHOD(@selector(setUid:callback:))
WX_EXPORT_METHOD(@selector(setTag:callback:))
WX_EXPORT_METHOD(@selector(setUserData:callback:))

@end
