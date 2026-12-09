//
//  DCUniMPConfiguration.h
//  libPDRCore
//
//  Created by XHY on 2020/6/16.
//  Copyright © 2020 DCloud. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// How to open a mini app page.
typedef NS_ENUM(NSUInteger,DCUniMPOpenMode) {
    /// Present the mini app’s DCUniMPViewController from the host’s visible view controller using presentViewController:animated:completion:.
    DCUniMPOpenModePresent,
    /// Push the mini app’s DCUniMPViewController onto the visible host view controller’s navigation controller using pushViewController:animated:. If there is no navigation controller, use DCUniMPOpenModePresent.
    DCUniMPOpenModePush
};

@interface DCUniMPConfiguration : NSObject

@property (nonatomic, strong, nullable) id extraData; /**< Data passed to the target mini app. Accepts NSString or NSDictionary. Defaults to nil.*/
@property (nonatomic, copy, nullable) NSString *fromAppid; /**< App ID of the source mini app when it opens another mini app. */
@property (nonatomic, copy, nullable) NSString *path;  /**< Page path. An empty path opens the home page. The part after ? is the query string, for example "pages/component/view/view?a=1&b=2". Defaults to nil.*/
@property (nonatomic, assign) NSInteger scene; /**< Host-defined launch scene value for the mini app. */
@property (nonatomic, assign) BOOL enableBackground;    /**< Whether to keep the mini app running in the background when the user exits it. Defaults to NO.*/
@property (nonatomic, assign) BOOL showAnimated;    /**< Whether to animate showing the mini app. Defaults to YES. */
@property (nonatomic, assign) BOOL hideAnimated;    /**< Whether to animate hiding the mini app. Defaults to YES.*/
@property (nonatomic, assign) DCUniMPOpenMode openMode;  /**< How to open the mini app. Defaults to DCUniMPOpenModePresent.*/
@property(nonatomic, assign) BOOL enableGestureClose;   /**< Whether to allow closing the mini app with a gesture. Defaults to NO. */


@property (nonatomic, strong, nullable) NSDictionary *arguments __attribute__((deprecated("Scheduled for deprecation. Use extraData instead.")));
@property (nonatomic, copy, nullable) NSString *redirectPath __attribute__((deprecated("Scheduled for deprecation. Use path instead.")));

@end

NS_ASSUME_NONNULL_END
