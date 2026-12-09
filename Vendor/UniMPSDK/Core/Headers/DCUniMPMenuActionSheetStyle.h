//
//  DCUniMPMenuActionSheetStyle.h
//  libPDRCore
//
//  Created by XHY on 2020/2/5.
//  Copyright © 2020 DCloud. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DCUniMPCapsuleButtonStyle : NSObject
/// Capsule button background color. Accepts "#RRGGBB" and "rgba(R,G,B,A)" strings.
@property (nonatomic, copy) NSString *backgroundColor;
/// Text color for the capsule button's menu and close controls. Accepts "#RRGGBB" and "rgba(R,G,B,A)" strings.
@property (nonatomic, copy) NSString *textColor;
/// Capsule button background color when pressed. Accepts "#RRGGBB" and "rgba(R,G,B,A)" strings.
@property (nonatomic, copy) NSString *highlightColor;
/// Capsule button border color. Accepts "#RRGGBB" and "rgba(R,G,B,A)" strings.
@property (nonatomic, copy) NSString *borderColor;

@end

@interface DCUniMPMenuActionSheetStyle : NSObject

/// Action sheet button text color. Accepts "#RRGGBB" and "rgba(R,G,B,A)" strings. Defaults to black.
@property (nonatomic, copy) NSString *textColor;

/// Action sheet button text size. Defaults to 16.
@property (nonatomic, assign) CGFloat fontSize;

/// Action sheet button text weight. Accepts "normal" (regular) or "bold". Defaults to "normal".
@property (nonatomic, copy) NSString *fontWeight;

@end


@interface DCUniMPMenuActionSheetItem : NSObject

/// Title.
@property (nonatomic, copy) NSString *title;

/// Item identifier returned when the corresponding action sheet item is tapped.
@property (nonatomic, copy) NSString *identifier;


/// Creates an action sheet item.
/// @param title Item title.
/// @param identifier Item identifier.
- (instancetype)initWithTitle:(NSString *)title identifier:(NSString *)identifier;

@end

NS_ASSUME_NONNULL_END
