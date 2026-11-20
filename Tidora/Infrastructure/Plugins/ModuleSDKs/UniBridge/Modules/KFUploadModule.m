#import "KFUploadModule.h"
#import "Tidora-Swift.h"

@implementation KFUploadModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(singleUpOss:callback:))
WX_EXPORT_METHOD(@selector(singleUpS3:callback:))
WX_EXPORT_METHOD(@selector(uploadList:callback:))

@end
