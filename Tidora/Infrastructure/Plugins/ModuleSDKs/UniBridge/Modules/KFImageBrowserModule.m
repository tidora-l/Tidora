#import "KFImageBrowserModule.h"
#import "Tidora-Swift.h"

@implementation KFImageBrowserModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(openBrowser:callback:))
WX_EXPORT_METHOD(@selector(fuc_hide))
WX_EXPORT_METHOD(@selector(hide))
WX_EXPORT_METHOD(@selector(getVideoCover:callback:))

@end
