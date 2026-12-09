//
//  BuglyConfig.h
//  Bugly
//
//  Copyright (c) 2016 Tencent. All rights reserved.
//

#pragma once

#define BLY_UNAVAILABLE(x) __attribute__((unavailable(x)))

#if __has_feature(nullability)
#define BLY_NONNULL __nonnull
#define BLY_NULLABLE __nullable
#define BLY_START_NONNULL _Pragma("clang assume_nonnull begin")
#define BLY_END_NONNULL _Pragma("clang assume_nonnull end")
#else
#define BLY_NONNULL
#define BLY_NULLABLE
#define BLY_START_NONNULL
#define BLY_END_NONNULL
#endif

#import <Foundation/Foundation.h>

#import "BuglyLog.h"

BLY_START_NONNULL

@protocol BuglyDelegate <NSObject>

@optional
/**
 *  Called when an exception occurs.
 *
 *  @param exception Exception information.
 *
 *  @return Additional data to include in the exception report.
 */
- (NSString * BLY_NULLABLE)attachmentForException:(NSException * BLY_NULLABLE)exception;

/**
 *  Called when a SIGKILL occurs.
 *
 *  @param exception Exception information.
 *
 *  @return App-defined data to include in the SIGKILL report.
 */
- (NSString * BLY_NULLABLE)attachmentForSigkill;

/**
 *  Called when a strategy is activated.
 *
 *  @param tacticInfo
 *
 *  @return Whether the app should show a dialog.
 */
- (BOOL) h5AlertForTactic:(NSDictionary *)tacticInfo;

@end

@interface BuglyConfig : NSObject

/**
 *  Enable SDK debug output. Disabled by default.
 */
@property (nonatomic, assign) BOOL debugMode;

/**
 *  Set a custom channel identifier.
 */
@property (nonatomic, copy) NSString *channel;

/**
 *  Set a custom version number.
 */
@property (nonatomic, copy) NSString *version;

/**
 *  Set a custom unique device identifier.
 */
@property (nonatomic, copy) NSString *deviceIdentifier;

/**
 *  Enable stall monitoring. Disabled by default.
 */
@property (nonatomic) BOOL blockMonitorEnable;

/**
 *  Stall detection interval in seconds.
 */
@property (nonatomic) NSTimeInterval blockMonitorTimeout;

/**
 *  Set the App Group ID when using the Bugly iOS Extension SDK.
 */
@property (nonatomic, copy) NSString *applicationGroupIdentifier;

/**
 *  Enable in-process recovery. Enabled by default.
 */
@property (nonatomic) BOOL symbolicateInProcessEnable;

/**
 *  Record abnormal exit events. Disabled by default.
 */
@property (nonatomic) BOOL unexpectedTerminatingDetectionEnable;

/**
 *  Record page information. Enabled by default.
 */
@property (nonatomic) BOOL viewControllerTrackingEnable;

/**
 *  Bugly Delegate
 */
@property (nonatomic, assign) id<BuglyDelegate> delegate;

/**
 * Controls custom log reporting. Defaults to BuglyLogLevelSilent, which disables logging.
 * With BuglyLogLevelWarn, crash reports include logs emitted by the Warn and Error APIs.
 */
@property (nonatomic, assign) BuglyLogLevel reportLogLevel;

/**
 *  Crash data filter. Reports are suppressed if a module name in the crash stack contains a configured keyword.
 *  For example, add SogouInputIPhone.dylib to filter crash stacks containing the Sogou input method.
 */
@property (nonatomic, copy) NSArray *excludeModuleFilter;

/**
 * Enable console log reporting. Enabled by default.
 */
@property (nonatomic, assign) BOOL consolelogEnable;

/**
 * Crash exit timeout. If the app is still running when the timeout expires, Bugly aborts the process.
 * Defaults to 5 seconds.
 * Set to 0 to disable automatic abort.
 */
@property (nonatomic, assign) NSUInteger crashAbortTimeout;

/**
 *  Set a custom domain for network requests and crash reporting.
 */
@property (nonatomic, copy) NSString *crashServerUrl;

@end
BLY_END_NONNULL
