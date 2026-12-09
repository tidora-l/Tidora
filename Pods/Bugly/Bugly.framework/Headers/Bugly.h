//
//  Bugly.h
//
//  Version: 2.6(1)
//
//  Copyright (c) 2017 Tencent. All rights reserved.
//

#import <Foundation/Foundation.h>

#import "BuglyConfig.h"
#import "BuglyLog.h"

BLY_START_NONNULL

@interface Bugly : NSObject

/**
 *  Initialize Bugly with the default configuration.
 *
 *  @param appId Unique app identifier assigned during Bugly registration.
 */
+ (void)startWithAppId:(NSString * BLY_NULLABLE)appId;

/**
 *  Initialize Bugly with the specified configuration.
 *
 *  @param appId Unique app identifier assigned during Bugly registration.
 *  @param config BuglyConfig instance to use.
 */
+ (void)startWithAppId:(NSString * BLY_NULLABLE)appId
                config:(BuglyConfig * BLY_NULLABLE)config;

/**
 *  Initialize Bugly with the specified configuration.
 *
 *  @param appId Unique app identifier assigned during Bugly registration.
 *  @param development Whether this is a development device.
 *  @param config BuglyConfig instance to use.
 */
+ (void)startWithAppId:(NSString * BLY_NULLABLE)appId
     developmentDevice:(BOOL)development
                config:(BuglyConfig * BLY_NULLABLE)config;

/**
 *  Set the user identifier.
 *
 *  @param userId User identifier.
 */
+ (void)setUserIdentifier:(NSString *)userId;

/**
 *  Update the app version information.
 *
 *  @param version App version information.
 */
+ (void)updateAppVersion:(NSString *)version;

/**
 *  Set key data to include in crash reports.
 *
 *  @param value KEY
 *  @param key VALUE
 */
+ (void)setUserValue:(NSString *)value
              forKey:(NSString *)key;

/**
 *  Get the user ID.
 *
 *  @return USER ID
 */
+ (NSString *)buglyUserIdentifier;

/**
 *  Get key data.
 *
 *  @return Key data.
 */
+ (NSDictionary * BLY_NULLABLE)allUserValues;

/**
 *  Set the tag.
 *
 *  @param tag Tag ID, which can be created on the website.
 */
+ (void)setTag:(NSUInteger)tag;

/**
 *  Get the currently configured tag.
 *
 *  @return Current tag ID.
 */
+ (NSUInteger)currentTag;

/**
 *  Get the device ID.
 *
 *  @return Device ID.
 */
+ (NSString *)buglyDeviceId;

/**
 *  Report a custom Objective-C exception.
 *
 *  @param exception Exception information.
 */
+ (void)reportException:(NSException *)exception;

/**
 *  Report an error.
 *
 *  @param error Error information.
 */
+ (void)reportError:(NSError *)error;

/**
 *    @brief Report a custom error.
 *
 *    @param category    Category (Cocoa=3, CSharp=4, JS=5, Lua=6).
 *    @param aName       Error name.
 *    @param aReason     Error reason.
 *    @param aStackArray Stack trace.
 *    @param info        Additional data.
 *    @param terminate   Whether to terminate the app process after reporting.
 */
+ (void)reportExceptionWithCategory:(NSUInteger)category
                               name:(NSString *)aName
                             reason:(NSString *)aReason
                          callStack:(NSArray *)aStackArray
                          extraInfo:(NSDictionary *)info
                       terminateApp:(BOOL)terminate;

/**
 *  SDK version information.
 *
 *  @return SDK version number.
 */
+ (NSString *)sdkVersion;

/**
 *  App version information.
 *
 *  @return SDK version number.
 */
+ (NSString *)appVersion;

/**
 *  Checks whether the app has crashed repeatedly at startup.
 *  Three crashes within five seconds of starting the SDK count as repeated startup crashes.
 *
 *  @return Whether repeated startup crashes were detected.
 */
+ (BOOL)isAppCrashedOnStartUpExceedTheLimit;

/**
 *  Disable Bugly monitoring.
 */
+ (void)closeCrashReport;

BLY_END_NONNULL

@end
