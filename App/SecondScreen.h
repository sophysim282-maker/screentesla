#import <UIKit/UIKit.h>
/// Full-screen "Mac second screen" mode: finds the ScreenLink sender running on a Mac,
/// shows its virtual display and turns touches into clicks, drags and scrolling.
@interface SecondScreenController : UIViewController
@property(nonatomic,copy) void (^status)(NSString *);
@end
