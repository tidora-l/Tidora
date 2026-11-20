//
//  AgoraRtcEngineModule.m
//  Tidora
//

#import "AgoraRtcEngineModule.h"
#import "Tidora-Swift.h"

@implementation AgoraRtcEngineModule

@synthesize weexInstance = _weexInstance;

- (instancetype)init {
    self = [super init];
    if (self) {
        [self initManager];
    }
    return self;
}

- (void)setWeexInstance:(WXSDKInstance *)weexInstance {
    _weexInstance = weexInstance;
}

WX_EXPORT_METHOD(@selector(callMethod::))
WX_EXPORT_METHOD(@selector(getCapabilities:))
WX_EXPORT_METHOD(@selector(detectPersonPresenceFromFrame:callback:))
WX_EXPORT_METHOD(@selector(cancelPersonPresenceFromFrame:))
WX_EXPORT_METHOD(@selector(releasePersonDetector:))

@end
