#import "KFIAPModule.h"
#import "Tidora-Swift.h"

@implementation KFIAPModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(startPurchase:callback:))
WX_EXPORT_METHOD(@selector(finishOrder:))
WX_EXPORT_METHOD(@selector(sendAllPurchase:callback:))
WX_EXPORT_METHOD_SYNC(@selector(findStorefront))

@end
