#import "KFAmplifyLivenessModule.h"
#import "Tidora-Swift.h"

@implementation KFAmplifyLivenessModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(showAmplifyLivenessFace:callback:))

@end
