#import "KFLegacyToolModule.h"
#import "Tidora-Swift.h"

@implementation KFLegacyToolModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(deleteFile:callback:))
WX_EXPORT_METHOD(@selector(abort))

@end
