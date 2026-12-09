//
//  BuglyLog.h
//  Bugly
//
//  Copyright (c) 2017 Tencent. All rights reserved.
//

#import <Foundation/Foundation.h>

// Log level for Bugly Log
typedef NS_ENUM(NSUInteger, BuglyLogLevel) {
    BuglyLogLevelSilent  = 0,
    BuglyLogLevelError   = 1,
    BuglyLogLevelWarn    = 2,
    BuglyLogLevelInfo    = 3,
    BuglyLogLevelDebug   = 4,
    BuglyLogLevelVerbose = 5,
};
#pragma mark -

OBJC_EXTERN void BLYLog(BuglyLogLevel level, NSString *format, ...) NS_FORMAT_FUNCTION(2, 3);

OBJC_EXTERN void BLYLogv(BuglyLogLevel level, NSString *format, va_list args) NS_FORMAT_FUNCTION(2, 0);

#pragma mark -
#define BUGLY_LOG_MACRO(_level, fmt, ...) [BuglyLog level:_level tag:nil log:fmt, ##__VA_ARGS__]

#define BLYLogError(fmt, ...)   BUGLY_LOG_MACRO(BuglyLogLevelError, fmt, ##__VA_ARGS__)
#define BLYLogWarn(fmt, ...)    BUGLY_LOG_MACRO(BuglyLogLevelWarn,  fmt, ##__VA_ARGS__)
#define BLYLogInfo(fmt, ...)    BUGLY_LOG_MACRO(BuglyLogLevelInfo, fmt, ##__VA_ARGS__)
#define BLYLogDebug(fmt, ...)   BUGLY_LOG_MACRO(BuglyLogLevelDebug, fmt, ##__VA_ARGS__)
#define BLYLogVerbose(fmt, ...) BUGLY_LOG_MACRO(BuglyLogLevelVerbose, fmt, ##__VA_ARGS__)

#pragma mark - Interface
@interface BuglyLog : NSObject

/**
 *    @brief  Initialize the logging module.
 *
 *    @param level Default log level. Defaults to BLYLogLevelSilent.
 *
 *    @param printConsole Whether to log to the console. Defaults to NO.
 */
+ (void)initLogger:(BuglyLogLevel) level consolePrint:(BOOL)printConsole;

/**
 *    @brief Log a message at BLYLogLevelInfo.
 *
 *    @param format   Log content. The log buffer is limited to 30K characters and 200 entries.
 */
+ (void)log:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);

/**
 *    @brief  Log a message.
 *
 *    @param level Log level.
 *    @param message   Log content. The log buffer is limited to 30K characters and 200 entries.
 */
+ (void)level:(BuglyLogLevel) level logs:(NSString *)message;

/**
 *    @brief  Log a message.
 *
 *    @param level Log level.
 *    @param format   Log content. The log buffer is limited to 30K characters and 200 entries.
 */
+ (void)level:(BuglyLogLevel) level log:(NSString *)format, ... NS_FORMAT_FUNCTION(2, 3);

/**
 *    @brief  Log a message.
 *
 *    @param level  Log level.
 *    @param tag    Log category.
 *    @param format   Log content. The log buffer is limited to 30K characters and 200 entries.
 */
+ (void)level:(BuglyLogLevel) level tag:(NSString *) tag log:(NSString *)format, ... NS_FORMAT_FUNCTION(3, 4);

@end
