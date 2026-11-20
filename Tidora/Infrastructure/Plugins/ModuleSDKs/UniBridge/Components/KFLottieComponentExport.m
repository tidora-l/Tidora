#import "WeexSDK.h"
#import "Tidora-Swift.h"

@implementation KFLottieComponent (WXExport)

WX_EXPORT_METHOD(@selector(play:))
WX_EXPORT_METHOD(@selector(pause))
WX_EXPORT_METHOD(@selector(resume))
WX_EXPORT_METHOD(@selector(stop))
WX_EXPORT_METHOD(@selector(setFrame:))
WX_EXPORT_METHOD(@selector(setProgress:))
WX_EXPORT_METHOD(@selector(setSpeed:))
WX_EXPORT_METHOD(@selector(setEventStep:))
WX_EXPORT_METHOD_SYNC(@selector(isAnimationPlaying))
WX_EXPORT_METHOD_SYNC(@selector(animationDuration))

@end
