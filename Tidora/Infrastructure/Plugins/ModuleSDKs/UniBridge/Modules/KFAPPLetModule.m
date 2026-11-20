#import "KFAPPLetModule.h"
#import "Tidora-Swift.h"

@implementation KFAPPLetModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD_SYNC(@selector(bundleId))
WX_EXPORT_METHOD_SYNC(@selector(deviceModel))
WX_EXPORT_METHOD_SYNC(@selector(getDeviceModel))
WX_EXPORT_METHOD_SYNC(@selector(uniBasePlatform))
WX_EXPORT_METHOD_SYNC(@selector(SDKVer))
WX_EXPORT_METHOD_SYNC(@selector(getCustomerInfo))
WX_EXPORT_METHOD_SYNC(@selector(isInstall:))
WX_EXPORT_METHOD_SYNC(@selector(getCustomerData:))
WX_EXPORT_METHOD_SYNC(@selector(putPackageData:))
WX_EXPORT_METHOD_SYNC(@selector(setDefaultApplet:))
WX_EXPORT_METHOD_SYNC(@selector(getCustomerExtra))
WX_EXPORT_METHOD_SYNC(@selector(setCustomerExtra:))
WX_EXPORT_METHOD_SYNC(@selector(setAppletInfo:))
WX_EXPORT_METHOD_SYNC(@selector(setUid:))
WX_EXPORT_METHOD(@selector(fuc_applet_open:callback:))
WX_EXPORT_METHOD(@selector(openNewApplet:callback:))
WX_EXPORT_METHOD(@selector(fuc_applet_close))
WX_EXPORT_METHOD(@selector(fuc_openKFApp:))
WX_EXPORT_METHOD(@selector(open:callback:))
WX_EXPORT_METHOD(@selector(close))

@end
