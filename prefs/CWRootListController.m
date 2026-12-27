#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface CWRootListController : PSListController
@end

@implementation CWRootListController
- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    return _specifiers;
}
@end
