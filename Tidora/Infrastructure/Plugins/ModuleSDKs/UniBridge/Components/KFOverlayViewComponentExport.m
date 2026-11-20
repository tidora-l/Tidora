#import "WeexSDK.h"
#import "Tidora-Swift.h"

@implementation KFOverlayViewComponent (WXExport)

WX_EXPORT_METHOD(@selector(takeSnapshot:callback:))
WX_EXPORT_METHOD(@selector(startMockCallVideo:callback:))
WX_EXPORT_METHOD(@selector(stopMockCallVideo:))
WX_EXPORT_METHOD(@selector(setHost:))
WX_EXPORT_METHOD(@selector(bringToFront:))

@end
