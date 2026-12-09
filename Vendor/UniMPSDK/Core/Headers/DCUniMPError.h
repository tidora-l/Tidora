//
//  DCUniMPError.h
//  libPDRCore
//
//  Created by XHY on 2020/6/15.
//  Copyright © 2020 DCloud. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

static NSString * const DCUniMPErrorDomain = @"DCUniMPErrorDomain";

typedef NS_ENUM(NSInteger,DCUniMPErrorCode) {
    /// Unknown error.
    DCUniMPErrorUnknown = -999,
    /// Invalid arguments.
    DCUniMPErrorInvalidArgument = -1,
    /// Permission denied.
    DCUniMPErrorNotPermission = -2,
    /// The host has no message listener.
    DCUniMPErrorHostNotListen = -3,
    /// App resources are missing.
    DCUniMPErrorUniMPResourcesDoesNotExist = -1001,
    /// The app was not built in v3 mode.
    DCUniMPErrorNotCompiledByV3Mode = -1002,
    /// Failed to install (extract) app resources.
    DCUniMPErrorUniMPResourcesInstallError = -1003,
    /// Duplicate call.
    DCUniMPErrorRepeatedBehavior = -2001,
    /// The mini app is not running.
    DCUniMPErrorUniMPNotRunning = -3001,
    /// A mini app is already running.
    DCUniMPErrorExistOtherUniMPRunning = -3002,
    /// The maximum number of open mini apps has been reached.
    DCUniMPErrorAppCountLimit = -3003,
    /// An instance of the same mini app is already open.
    DCUniMPErrorExistSameUniMPRunning = - 3004
};
NS_ASSUME_NONNULL_END
