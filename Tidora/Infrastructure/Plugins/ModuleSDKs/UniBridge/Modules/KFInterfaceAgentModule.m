#import "KFInterfaceAgentModule.h"
#import "Tidora-Swift.h"

@implementation KFInterfaceAgentModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(requestInterfaceAgent:callback:))

@end
