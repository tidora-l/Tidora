#import "KFMqttModule.h"
#import "Tidora-Swift.h"

@implementation KFMqttModule
@synthesize weexInstance = _weexInstance;

WX_EXPORT_METHOD(@selector(connect:callback:))
WX_EXPORT_METHOD(@selector(disConnect:callback:))
WX_EXPORT_METHOD_SYNC(@selector(checkStatusSync))
WX_EXPORT_METHOD(@selector(subscribeToTopic:callback:))
WX_EXPORT_METHOD(@selector(unsubscribeTopic:callback:))
WX_EXPORT_METHOD(@selector(sendMsg:callback:))
WX_EXPORT_METHOD(@selector(syncMessage:callback:))
WX_EXPORT_METHOD(@selector(syncMessageCh:callback:))
WX_EXPORT_METHOD(@selector(syncClubMember:callback:))
WX_EXPORT_METHOD_SYNC(@selector(setAppBadgeNumber:))
WX_EXPORT_METHOD(@selector(requestAPNSToken:callback:))
WX_EXPORT_METHOD(@selector(registerRemoteAPNS:callback:))
WX_EXPORT_METHOD(@selector(getRemoteAPNSInfo:callback:))
WX_EXPORT_METHOD(@selector(deleteRemoteAPNSInfo:callback:))

@end
