#import "WeexSDK.h"
#import "Tidora-Swift.h"

@implementation NTVideoRecordAndPlayComponent (WXExport)

WX_EXPORT_METHOD(@selector(play))
WX_EXPORT_METHOD(@selector(pause))
WX_EXPORT_METHOD(@selector(replay))
WX_EXPORT_METHOD(@selector(muted:))
WX_EXPORT_METHOD(@selector(changeConfig:))
WX_EXPORT_METHOD(@selector(startRecord))
WX_EXPORT_METHOD(@selector(stopRecord))

@end

@implementation NTVideoReadAfterComponent (WXExport)

WX_EXPORT_METHOD(@selector(play))
WX_EXPORT_METHOD(@selector(pause))
WX_EXPORT_METHOD(@selector(replay))
WX_EXPORT_METHOD(@selector(muted:))
WX_EXPORT_METHOD(@selector(changeConfig:))

@end
