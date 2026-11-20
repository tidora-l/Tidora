#import "KFAdjustModule.h"
#import "Tidora-Swift.h"

@implementation KFAdjustModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(init:callback:))
WX_EXPORT_METHOD(@selector(event:callback:))
WX_EXPORT_METHOD(@selector(getAttribution:callback:))
WX_EXPORT_METHOD(@selector(getAdId:callback:))
WX_EXPORT_METHOD_SYNC(@selector(getIDFA))
WX_EXPORT_METHOD(@selector(setEnabled:))
WX_EXPORT_METHOD(@selector(requestTrackingAuthorization:callback:))
WX_EXPORT_METHOD(@selector(fuc_checkForNewAttStatus))
WX_EXPORT_METHOD_SYNC(@selector(appTrackingAuthorizationStatus))
WX_EXPORT_METHOD(@selector(sdkVersion:))

@end
