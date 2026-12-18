#import "MetalView.h"
#import "TouchOverlayView.h"
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>

@implementation MetalView

+ (Class)layerClass {
    return [CAMetalLayer class];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        CAMetalLayer* metalLayer = (CAMetalLayer*)self.layer;
        metalLayer.device = MTLCreateSystemDefaultDevice();
        metalLayer.pixelFormat = MTLPixelFormatBGRA8Unorm;
        metalLayer.framebufferOnly = YES;
    }
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window || !self.superview) return;
    // Attach TouchOverlayView once to the root view controller's view above all Metal layers
    UIView* rootView = self.superview;
    for (UIView* sub in rootView.subviews) {
        if ([sub isKindOfClass:[TouchOverlayView class]]) {
            [rootView bringSubviewToFront:sub];
            return;
        }
    }
    TouchOverlayView* touchOverlay = [[TouchOverlayView alloc] initWithFrame:rootView.bounds];
    touchOverlay.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [rootView addSubview:touchOverlay];
}

@end
