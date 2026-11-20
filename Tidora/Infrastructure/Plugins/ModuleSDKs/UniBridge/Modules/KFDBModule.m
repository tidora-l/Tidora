#import "KFDBModule.h"
#import "Tidora-Swift.h"

@implementation KFDBModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(open:callback:))
WX_EXPORT_METHOD_SYNC(@selector(isOpen:))
WX_EXPORT_METHOD(@selector(close:callback:))
WX_EXPORT_METHOD(@selector(selectSql:callback:))
WX_EXPORT_METHOD(@selector(executeSql:callback:))

@end
