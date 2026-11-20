#import "KFTFLiteModule.h"
#import "Tidora-Swift.h"

@implementation KFTFLiteModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(getNSFWScore:callback:))
WX_EXPORT_METHOD(@selector(faceDetector:callback:))
WX_EXPORT_METHOD_SYNC(@selector(showFaceVideoView:callback:))
WX_EXPORT_METHOD_SYNC(@selector(dismissFaceVideoView))

@end
