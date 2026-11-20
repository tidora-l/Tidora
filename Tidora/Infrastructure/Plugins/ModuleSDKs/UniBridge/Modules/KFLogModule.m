#import "KFLogModule.h"
#import "Tidora-Swift.h"

@implementation KFLogModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(logConfig:))
WX_EXPORT_METHOD(@selector(writeLog:))
WX_EXPORT_METHOD_SYNC(@selector(getLogMessagePath))
WX_EXPORT_METHOD(@selector(deleteLogMessage:))
WX_EXPORT_METHOD_SYNC(@selector(getCrashMessagePath))
WX_EXPORT_METHOD(@selector(deleteCrashMessage:))

@end
