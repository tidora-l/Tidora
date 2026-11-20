#import "KFAudioModule.h"
#import "Tidora-Swift.h"

@implementation KFAudioModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(startRing:))
WX_EXPORT_METHOD(@selector(stopRing:))
WX_EXPORT_METHOD(@selector(playSound:))
WX_EXPORT_METHOD(@selector(setAudioSessionActive:))
WX_EXPORT_METHOD_SYNC(@selector(getRingPath))
WX_EXPORT_METHOD(@selector(setAudioSession:))

@end
