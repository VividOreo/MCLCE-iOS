#import "TouchOverlayView.h"
#include "INP_iOS_Bridge.h"
#include "iOS_WinCompat.h"
#include "4J_Input.h"
#include <cmath>

@interface TouchOverlayView ()
@property (nonatomic, strong) UITouch* moveTouch;
@property (nonatomic, assign) CGPoint moveOrigin;
@property (nonatomic, strong) UIView* stickBase;
@property (nonatomic, strong) UIView* stickKnob;

@property (nonatomic, strong) UITouch* lookTouch;
@property (nonatomic, assign) CGPoint lastLookPoint;
@property (nonatomic, assign) float lookVelX;
@property (nonatomic, assign) float lookVelY;

@property (nonatomic, assign) float stickX;
@property (nonatomic, assign) float stickY;
@property (nonatomic, assign) uint32_t buttonMask;

@property (nonatomic, strong) NSMutableArray<UIView*>* controlViews;
@property (nonatomic, strong) UIButton* toggleBtn;
@property (nonatomic, assign) BOOL controlsHidden;
@property (nonatomic, strong) CADisplayLink* decayLink;
@end

@implementation TouchOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.multipleTouchEnabled = YES;
        self.backgroundColor = UIColor.clearColor;
        self.controlViews = [NSMutableArray array];

        // Visual floating thumbstick
        self.stickBase = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 110, 110)];
        self.stickBase.layer.cornerRadius = 55;
        self.stickBase.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.15];
        self.stickBase.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
        self.stickBase.layer.borderWidth = 2.0;
        self.stickBase.hidden = YES;
        self.stickBase.userInteractionEnabled = NO;
        [self addSubview:self.stickBase];

        self.stickKnob = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 46, 46)];
        self.stickKnob.layer.cornerRadius = 23;
        self.stickKnob.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.45];
        self.stickKnob.hidden = YES;
        self.stickKnob.userInteractionEnabled = NO;
        [self addSubview:self.stickKnob];

        [self setupButtons];

        self.decayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(updateTouchPad)];
        [self.decayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (void)dealloc {
    [self.decayLink invalidate];
}

- (UIButton*)makePadButton:(NSString*)title mask:(uint32_t)mask size:(CGSize)sz {
    UIButton* btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = CGRectMake(0, 0, sz.width, sz.height);
    btn.layer.cornerRadius = MIN(sz.width, sz.height) * 0.5;
    btn.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.42];
    btn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    btn.layer.borderWidth = 1.5;
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    btn.tag = (NSInteger)mask;

    [btn addTarget:self action:@selector(btnDown:) forControlEvents:UIControlEventTouchDown];
    [btn addTarget:self action:@selector(btnUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];

    [self addSubview:btn];
    [self.controlViews addObject:btn];
    return btn;
}

- (void)setupButtons {
    CGSize face = CGSizeMake(50, 50);
    CGSize trig = CGSizeMake(58, 42);
    CGSize small = CGSizeMake(48, 34);

    // Face buttons (right side)
    [self makePadButton:@"A" mask:_360_JOY_BUTTON_A size:face];
    [self makePadButton:@"B" mask:_360_JOY_BUTTON_B size:face];
    [self makePadButton:@"X" mask:_360_JOY_BUTTON_X size:face];
    [self makePadButton:@"Y" mask:_360_JOY_BUTTON_Y size:face];

    // Triggers (Mine / Place)
    [self makePadButton:@"RT" mask:_360_JOY_BUTTON_RT size:trig];
    [self makePadButton:@"LT" mask:_360_JOY_BUTTON_LT size:trig];

    // Hotbar Bumpers & Pause
    [self makePadButton:@"LB" mask:_360_JOY_BUTTON_LB size:small];
    [self makePadButton:@"RB" mask:_360_JOY_BUTTON_RB size:small];
    [self makePadButton:@"II" mask:_360_JOY_BUTTON_START size:small];

    // Hide/Show toggle button (top-left)
    self.toggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.toggleBtn.frame = CGRectMake(16, 14, 54, 28);
    self.toggleBtn.layer.cornerRadius = 8;
    self.toggleBtn.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.35];
    self.toggleBtn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    self.toggleBtn.layer.borderWidth = 1.0;
    [self.toggleBtn setTitle:@"PAD" forState:UIControlStateNormal];
    [self.toggleBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.toggleBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11];
    [self.toggleBtn addTarget:self action:@selector(toggleControls) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.toggleBtn];
}

- (void)toggleControls {
    self.controlsHidden = !self.controlsHidden;
    for (UIView* v in self.controlViews) {
        v.hidden = self.controlsHidden;
    }
    self.toggleBtn.alpha = self.controlsHidden ? 0.35 : 1.0;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    UIEdgeInsets safe = self.safeAreaInsets;

    self.toggleBtn.frame = CGRectMake(safe.left + 12, MAX(safe.top, 10), 50, 26);

    CGFloat rx = w - safe.right - 20;
    CGFloat by = h - safe.bottom - 20;

    // Diamond cluster on bottom-right: A (bottom), B (right), X (left), Y (top)
    // Order matches controlViews insertion: A, B, X, Y, RT, LT, LB, RB, START
    if (self.controlViews.count >= 9) {
        self.controlViews[0].center = CGPointMake(rx - 75, by - 28);  // A
        self.controlViews[1].center = CGPointMake(rx - 28, by - 75);  // B
        self.controlViews[2].center = CGPointMake(rx - 122, by - 75); // X
        self.controlViews[3].center = CGPointMake(rx - 75, by - 122); // Y

        // RT (Mine) & LT (Use) above face buttons
        self.controlViews[4].center = CGPointMake(rx - 32, by - 178); // RT
        self.controlViews[5].center = CGPointMake(rx - 100, by - 178); // LT

        // LB / RB (Hotbar cycle) bottom-center flanking hotbar
        self.controlViews[6].center = CGPointMake(w * 0.5 - 155, by - 18); // LB
        self.controlViews[7].center = CGPointMake(w * 0.5 + 155, by - 18); // RB

        // Start / Pause top-right
        self.controlViews[8].center = CGPointMake(rx - 28, MAX(safe.top, 10) + 16); // START
    }
}

- (void)btnDown:(UIButton*)sender {
    self.buttonMask |= (uint32_t)sender.tag;
    sender.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.45];
}

- (void)btnUp:(UIButton*)sender {
    self.buttonMask &= ~(uint32_t)sender.tag;
    sender.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.42];
}

// Pass touches through if they hit empty space? No, capture empty space for joystick & camera look!
- (void)touchesBegan:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    if (self.controlsHidden) return;
    CGFloat halfW = self.bounds.size.width * 0.5;
    for (UITouch* t in touches) {
        CGPoint p = [t locationInView:self];
        if (p.x < halfW && !self.moveTouch) {
            self.moveTouch = t;
            self.moveOrigin = p;
            self.stickBase.center = p;
            self.stickKnob.center = p;
            self.stickBase.hidden = NO;
            self.stickKnob.hidden = NO;
        } else if (p.x >= halfW && !self.lookTouch) {
            self.lookTouch = t;
            self.lastLookPoint = p;
        }
    }
}

- (void)touchesMoved:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    for (UITouch* t in touches) {
        CGPoint p = [t locationInView:self];
        if (t == self.moveTouch) {
            const CGFloat maxRadius = 48.0;
            CGFloat dx = p.x - self.moveOrigin.x;
            CGFloat dy = p.y - self.moveOrigin.y;
            CGFloat dist = hypot(dx, dy);
            if (dist > maxRadius) {
                dx = (dx / dist) * maxRadius;
                dy = (dy / dist) * maxRadius;
            }
            self.stickKnob.center = CGPointMake(self.moveOrigin.x + dx, self.moveOrigin.y + dy);
            self.stickX = (float)(dx / maxRadius);
            self.stickY = (float)(-dy / maxRadius); // Y is up-positive in 4J
        } else if (t == self.lookTouch) {
            CGFloat dx = p.x - self.lastLookPoint.x;
            CGFloat dy = p.y - self.lastLookPoint.y;
            self.lastLookPoint = p;
            self.lookVelX = fmaxf(-1.0f, fminf(1.0f, (float)(dx * 0.085)));
            self.lookVelY = fmaxf(-1.0f, fminf(1.0f, (float)(-dy * 0.085)));
        }
    }
}

- (void)touchesEnded:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    for (UITouch* t in touches) {
        if (t == self.moveTouch) {
            self.moveTouch = nil;
            self.stickX = 0.0f;
            self.stickY = 0.0f;
            self.stickBase.hidden = YES;
            self.stickKnob.hidden = YES;
        } else if (t == self.lookTouch) {
            self.lookTouch = nil;
            self.lookVelX = 0.0f;
            self.lookVelY = 0.0f;
        }
    }
}

- (void)touchesCancelled:(NSSet<UITouch*>*)touches withEvent:(UIEvent*)event {
    [self touchesEnded:touches withEvent:event];
}

- (void)updateTouchPad {
    mcle_ios_touch_set(self.buttonMask, self.stickX, self.stickY, self.lookVelX, self.lookVelY);
    // Decay camera velocity when finger stops moving while still held down
    self.lookVelX *= 0.35f;
    self.lookVelY *= 0.35f;
}

@end
