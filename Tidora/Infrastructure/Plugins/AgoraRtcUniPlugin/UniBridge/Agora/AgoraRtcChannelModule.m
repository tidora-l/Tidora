//
//  AgoraRtcChannelModule.m
//  Tidora
//

#import "AgoraRtcChannelModule.h"
#import "Tidora-Swift.h"

@implementation AgoraRtcChannelModule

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

@end
