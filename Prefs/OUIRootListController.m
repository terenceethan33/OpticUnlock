#import <Preferences/PSListController.h>
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>

@interface OUIRootListController : PSListController
@end

@implementation OUIRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)enrollFace {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Enroll Face"
                                                                   message:@"Ready to capture 5 angles (Straight, Left, Right, Up, Down) with the front camera."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
