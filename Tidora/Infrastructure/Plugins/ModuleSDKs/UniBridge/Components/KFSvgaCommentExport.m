#import "WeexSDK.h"
#import "Tidora-Swift.h"

@implementation KFSvgaComment (WXExport)

WX_EXPORT_METHOD(@selector(play))
WX_EXPORT_METHOD(@selector(pause))
WX_EXPORT_METHOD(@selector(stop))
WX_EXPORT_METHOD(@selector(stepToFrame:andPlay:))

@end
