#import "KFToolModule.h"
#import "Tidora-Swift.h"

@implementation KFToolModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD_SYNC(@selector(deviceID))
WX_EXPORT_METHOD_SYNC(@selector(getApplnfo))
WX_EXPORT_METHOD_SYNC(@selector(vpnConnected))
WX_EXPORT_METHOD_SYNC(@selector(proxyOpened))
WX_EXPORT_METHOD_SYNC(@selector(carrierInfo))
WX_EXPORT_METHOD_SYNC(@selector(getDiskInfo))
WX_EXPORT_METHOD_SYNC(@selector(getAgoraVersion))
WX_EXPORT_METHOD_SYNC(@selector(getCurrentThermalStatus))
WX_EXPORT_METHOD_SYNC(@selector(batteryInfo))
WX_EXPORT_METHOD_SYNC(@selector(hasAgoraSnapshot))
WX_EXPORT_METHOD_SYNC(@selector(hasOverlayView))
WX_EXPORT_METHOD_SYNC(@selector(overlayViewLevel))
WX_EXPORT_METHOD(@selector(getClipboardData:callback:))
WX_EXPORT_METHOD(@selector(setKeepScreen:))
WX_EXPORT_METHOD_SYNC(@selector(locationAuthorizationStatusSync))
WX_EXPORT_METHOD(@selector(locationAuthorizationStatus:callback:))
WX_EXPORT_METHOD(@selector(getCurrentLocation:callback:))
WX_EXPORT_METHOD(@selector(startScreenShotMonitor:callback:))
WX_EXPORT_METHOD(@selector(stopScreenShotMonitor))
WX_EXPORT_METHOD(@selector(stopScreenShotMonitor:))
WX_EXPORT_METHOD(@selector(addScreenShield:callback:))
WX_EXPORT_METHOD(@selector(removeScreenShield:callback:))
WX_EXPORT_METHOD(@selector(installCrash:callback:))
WX_EXPORT_METHOD(@selector(deleteAllCrashFiles))
WX_EXPORT_METHOD(@selector(deleteCrashFilePath:))
WX_EXPORT_METHOD(@selector(uniSnapshot:))
WX_EXPORT_METHOD(@selector(installAppListener:callback:))
WX_EXPORT_METHOD(@selector(uniMpOnHide))
WX_EXPORT_METHOD_SYNC(@selector(imageCached:))
WX_EXPORT_METHOD(@selector(imageCacheByUrl:))
WX_EXPORT_METHOD(@selector(deleteFile:callback:))
WX_EXPORT_METHOD(@selector(detectPersonPresence:callback:))

@end
