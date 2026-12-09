//
//  DCUniMPInstance.h
//  DCUniMP
//
//  Created by XHY on 2020/1/14.
//  Copyright © 2020 DCloud. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "DCUniMPConfiguration.h"

/// Completion block for the operation.
/// @param success Whether the operation succeeded.
/// @param error Error details on failure.
typedef void(^DCUniMPResultBlock)(BOOL success, NSError *_Nullable error);

NS_ASSUME_NONNULL_BEGIN

@interface DCUniMPInstance : NSObject

@property (nonatomic, copy, readonly) NSString *appid; /**< The mini app's app ID. */
@property (nonatomic, strong) DCUniMPConfiguration *configuration; /**< The mini app configuration. */

/// Bring the mini app to the foreground.
/// @param completion Completion callback for the operation.
- (void)showWithCompletion:(DCUniMPResultBlock)completion;

/// Move the mini app to the background.
/// @param completion Completion callback for the operation.
- (void)hideWithCompletion:(DCUniMPResultBlock)completion;

/// Close the mini app.
/// @param completion Completion callback for the operation.
- (void)closeWithCompletion:(DCUniMPResultBlock)completion;

/// Send an event to the mini app.
/// @param event Event name.
/// @param data Event payload as an NSString or NSDictionary.
- (void)sendUniMPEvent:(NSString *)event data:(id __nullable)data;

@end

NS_ASSUME_NONNULL_END
