//
//  DCUniMPSDKEngine.h
//  DCUniMP
//
//  Created by XHY on 2020/1/14.
//  Copyright © 2020 DCloud. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "DCUniMPInstance.h"
#import "DCUniMPMenuActionSheetStyle.h"

/// Completion block for loading a mini app.
/// uniMPInstance: The mini app instance on success, or nil on failure.
/// error: Error details on failure.
typedef void(^DCUniMPCompletionBlock)(DCUniMPInstance *_Nullable uniMPInstance, NSError *_Nullable error);

NS_ASSUME_NONNULL_BEGIN

@protocol DCUniMPSDKEngineDelegate <NSObject>

///
/// Return data to the mini app.
/// result: Callback payload as an NSString or NSDictionary.
/// keepAlive: If YES, the callback can be invoked multiple times. Otherwise, it is removed after the first invocation.
typedef void (^DCUniMPKeepAliveCallback)(id result, BOOL keepAlive);

@optional
/// Intercepts taps on the capsule close button. Implementing this method makes the host responsible for closing the mini app.
/// @param appid appid
- (void)hookCapsuleCloseButtonClicked:(NSString *)appid;

/// Intercepts taps on the capsule menu button. Implementing this method makes the host responsible for presenting the menu.
/// @param appid appid
- (void)hookCapsuleMenuButtonClicked:(NSString *)appid;

/// Called when the capsule close button is tapped.
/// @param appid appid
- (void)closeButtonClicked:(NSString *)appid;

/// Called when an item in the capsule action sheet is tapped.
/// @param appid appid
/// @param identifier Action sheet item identifier.
- (void)defaultMenuItemClicked:(NSString *)appid identifier:(NSString *)identifier;

/// Returns the splash view shown when the mini app opens.
/// @param appid appid
- (UIView *)splashViewForApp:(NSString *)appid;

/// Called when the mini app closes.
/// @param appid appid
- (void)uniMPOnClose:(NSString *)appid;

/// Called when the mini app sends an event to the native host.
/// @param appid The mini app's app ID.
/// @param event Event name.
/// @param data Event payload as an NSString or NSDictionary.
/// @param callback Callback for returning data to the mini app.
- (void)onUniMPEventReceive:(NSString *)appid event:(NSString *)event data:(id)data callback:(DCUniMPKeepAliveCallback)callback;

#pragma mark - Deprecated APIs
/// Called when an item in the capsule action sheet is tapped.
/// @param identifier Action sheet item identifier.
- (void)defaultMenuItemClicked:(NSString *)identifier __attribute__((deprecated("Use -defaultMenuItemClicked:identifier:")));

/// Called when the mini app sends an event to the native host.
/// @param event Event name.
/// @param data Event payload as an NSString or NSDictionary.
/// @param callback Callback for returning data to the mini app.
- (void)onUniMPEventReceive:(NSString *)event data:(id)data callback:(DCUniMPKeepAliveCallback)callback __attribute__((deprecated("Use -onUniMPEventReceive:event:data:callback:")));

@end

@interface DCUniMPSDKEngine : NSObject

#pragma mark - SDK lifecycle
/// Initialize the SDK environment.
/// @param options Launch options.
+ (void)initSDKEnvironmentWithLaunchOptions:(NSDictionary *)options;

/// Release SDK resources.
+ (void)destory;

/// Enable or disable the web content inspector on iOS 16.4 and later.
+ (void)setWebContentInspection:(BOOL)inspectable;

#pragma mark - Mini app operations

/// Returns the DCUniMPViewController for an open mini app.
+ (UIViewController *)getUniMPViewController;

/// Returns the app's runtime path. Place app resources at this path.
/// @param appid appid
+ (NSString *)getUniMPRunPathWithAppid:(NSString *)appid;

/// Checks whether mini app resources already exist in the runtime directory.
/// @param appid appid
+ (BOOL)isExistsUniMP:(NSString *)appid;

/// Deploys WGT resources to the runtime directory.
/// @param appid appid
/// @param wgtPath Path to the WGT package.
/// @param password WGT extraction password. Pass nil if none is required.
/// @param error Receives the extraction error.
+ (BOOL)installUniMPResourceWithAppid:(NSString *)appid
                     resourceFilePath:(NSString *)wgtPath
                             password:(nullable NSString *)password
                                error:(NSError * *)error;

/// Launches a mini app.
/// @param appid appid
/// @param configuration Mini app configuration.
/// @param completionBlock Completion callback for the operation.
+ (void)openUniMP:(NSString *)appid
    configuration:(DCUniMPConfiguration *)configuration
        completed:(DCUniMPCompletionBlock)completionBlock;

/// Preloads a mini app.
/// @param appid appid
/// @param configuration Mini app configuration.
/// @param completionBlock Completion callback for the operation.
+ (void)preloadUniMP:(NSString *)appid
       configuration:(DCUniMPConfiguration * __nullable)configuration
           completed:(DCUniMPCompletionBlock)completionBlock;

/// Closes the currently displayed mini app.
+ (void)closeUniMP;

/// Returns the app ID of the currently displayed mini app.
+ (NSString *)getActiveUniMPAppid;


/// Returns the direct URL for the currently displayed mini app page.
+ (NSString *)getCurrentPageUrl;


/// Returns version information for the deployed mini app resources.
/// @param appid appid
/// Returns the version settings from the manifest.
/// {
///     "name": "1.0.0",     // App version name
///     "code": 100          // App version code
/// }
+ (NSDictionary *__nullable)getUniMPVersionInfoWithAppid:(NSString *)appid;

/// Controls native navigation bar visibility when leaving the mini app. Use this method to avoid flicker during navigation transitions.
/// When a mini app opens with DCUniMPOpenModePush and the native navigation bar is visible, the SDK hides it and restores its previous visibility when the mini app closes or pushes another native page. Use this method to override the restored visibility.
/// To keep the navigation bar hidden when pushing a native page from a mini app that was opened from a page with a visible navigation bar, call this method before pushing the page.
/// Applies only when the mini app was opened with push navigation.
/// @param hidden Whether to hide the navigation bar.
+ (void)whenUniMPCloseSetNavigationBarHidden:(BOOL)hidden;

/// Controls whether the SDK automatically manages native navigation bar visibility for mini apps opened with push navigation. Enabled by default.
/// @param isControl Bool
+ (void)setAutoControlNavigationBar:(BOOL)isControl;

#pragma mark - Capsule button

/// Configures the capsule button style.
/// @param capsuleButtonStyle DCUniMPCapsuleButtonStyle
+ (void)configCapsuleButtonStyle:(DCUniMPCapsuleButtonStyle *)capsuleButtonStyle;

/// Shows or hides the capsule button in the navigation bar. Visible by default.
/// @param capsuleButtonHidden Whether to hide the capsule button.
+ (void)setCapsuleButtonHidden:(BOOL)capsuleButtonHidden;

/// Configures the action sheet style used when the capsule menu button is tapped.
/// @param menuActionSheetStyle DCUniMPMenuActionSheetStyle
+ (void)configMenuActionSheetStyle:(DCUniMPMenuActionSheetStyle *)menuActionSheetStyle;

/// Configures global items for the capsule menu action sheet.
/// @param items Array of DCUniMPMenuActionSheetItem objects.
+ (void)setDefaultMenuItems:(NSArray<DCUniMPMenuActionSheetItem *> *)items;


/// Sets the DCUniMPSDKEngineDelegate.
/// @param delegate Delegate object.
+ (void)setDelegate:(id<DCUniMPSDKEngineDelegate>)delegate;

#pragma mark - App lifecycle
+ (void)applicationDidBecomeActive:(UIApplication *)application;
+ (void)applicationWillResignActive:(UIApplication *)application;
+ (void)applicationDidEnterBackground:(UIApplication *)application;
+ (void)applicationWillEnterForeground:(UIApplication *)application;


#pragma mark - Callbacks for URL schemes and universal links
+ (void)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options;
+ (void)application:(UIApplication *)application continueUserActivity:(NSUserActivity *)userActivity;

#pragma mark - Callbacks for remote notifications
+ (void)application:(UIApplication *)application didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken;
+ (void)application:(UIApplication *)application didFailToRegisterForRemoteNotificationsWithError:(NSError *)error;
+ (void)application:(UIApplication *)application didReceiveRemoteNotification:(NSDictionary *)userInfo;

#pragma mark - Callbacks for local notifications
+ (void)application:(UIApplication *)application didReceiveLocalNotification:(UILocalNotification *)notification;


#pragma mark - Deprecated APIs
/// Checks whether the app already exists in the runtime directory.
/// @param appid appid
+ (BOOL)isExistsApp:(NSString *)appid __attribute__((deprecated("Use -isExistsUniMP:")));

/// Returns the app's runtime path. Place app resources at this path.
/// @param appid appid
+ (NSString *)getAppRunPathWithAppid:(NSString *)appid __attribute__((deprecated("Use -getUniMPRunPathWithAppid:")));

/// Deploys the WGT app resource package to the runtime directory.
/// @param appid appid
/// @param wgtPath Path to the WGT app resource package.
+ (BOOL)releaseAppResourceToRunPathWithAppid:(NSString *)appid
                            resourceFilePath:(NSString *)wgtPath __attribute__((deprecated("Use -installUniMPResourceWithAppid:resourceFilePath:password:error:")));

/// Launches the app.
/// @param appid appid
/// @param arguments Launch arguments, accessible in the mini app through plus.runtime.arguments.
+ (void)openApp:(NSString *)appid
      arguments:(NSDictionary * __nullable)arguments __attribute__((deprecated("Use -openUniMP:configuration:completed:")));

/// Launches the app.
/// @param appid appid
/// @param arguments Launch arguments, accessible in the mini app through plus.runtime.arguments.
/// @param redirectPath Page to open after launch, for example "pages/component/view/view?a=1&b=2".
+ (void)openApp:(NSString *)appid
      arguments:(NSDictionary * _Nullable)arguments
   redirectPath:(NSString * _Nullable)redirectPath __attribute__((deprecated("Use -openUniMP:configuration:completed:")));

/// Shows or hides the capsule button in the navigation bar. Visible by default.
/// @param menuButtonHidden Whether to hide the capsule button.
+ (void)setMenuButtonHidden:(BOOL)menuButtonHidden __attribute__((deprecated("Use -setCapsuleButtonHidden:")));

/// Sends an event to the mini app.
/// @param event Event name.
/// @param data Event payload as an NSString or NSDictionary.
+ (void)sendUniMPEvent:(NSString *)event data:(id)data __attribute__((deprecated("Use DCUniMPInstance -sendUniMPEvent:data:")));

@end

NS_ASSUME_NONNULL_END
