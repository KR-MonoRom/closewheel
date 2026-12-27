#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

#define CW_DOMAIN CFSTR("com.monorom.closewheel")

static double pref(NSString *key, double fallback) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, CW_DOMAIN));
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : fallback;
}

static double ease(double x) {
    x = fmin(1, fmax(0, x));
    return x < .5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2;
}

static void collect(UIView *view, NSMutableArray *out, BOOL dock) {
    if (view.hidden || view.alpha < 0.01) return;
    if ([view isKindOfClass:NSClassFromString(@"SBIconView")]) {
        CGPoint c = [view.superview convertPoint:view.center toView:nil];
        if (!CGRectContainsPoint(UIScreen.mainScreen.bounds, c)) return;
        if (!dock) {
            for (UIView *p = view.superview; p; p = p.superview)
                if ([NSStringFromClass(p.class) containsString:@"Dock"]) return;
        }
        [out addObject:view];
        return;
    }
    for (UIView *sub in view.subviews) collect(sub, out, dock);
}


static NSUInteger generation = 0;
static NSHashTable *animated = nil;

static void cancelEffect(void) {
    generation++;
    for (UIView *v in animated.allObjects)
        for (NSString *key in @[@"cw.transform", @"cw.opacity", @"cw.z"])
            [v.layer removeAnimationForKey:key];
    [animated removeAllObjects];
}

// position, scale, spin, flip and depth of one icon at one moment
typedef struct { double x, y, s, rz, ry, z, a; } Pose;
typedef struct { double cx, cy, w, h, R, u, turns, dir, fit; NSInteger n; } Scene;

// styles 0-3 play in place, the others are formations; p runs 0..1, t is seconds
static Pose shape(int style, Scene sc, NSInteger k, CGPoint home, double p, double t) {
    Pose o = {home.x, home.y, 1, 0, 0, 0, 1};
    double n = sc.n, cx = sc.cx, cy = sc.cy, R = sc.R, u = sc.u, d = sc.dir;
    double base = (double)k / n * 2 * M_PI - M_PI_2;
    double spin = t * 2.4 * sc.turns * d;
    double a = base + spin, r = R;
    if (style < 4) {
        double dist = hypot(home.x - cx, home.y - cy) / hypot(cx, sc.h / 2);
        double q = fmin(1, fmax(0, (p - fmin(1, dist) * .35) / .65));
        if (style == 0) { o.y -= 22 * sin(M_PI * q); o.s = 1 + .25 * sin(M_PI * q); }
        if (style == 1) { double g = 1 + .7 * sin(M_PI * q); o.x = cx + (home.x - cx) * g; o.y = cy + (home.y - cy) * g; o.s = g; }
        if (style == 2) o.ry = d * 2 * M_PI * ease(q);
        if (style == 3) { o.rz = d * 2 * M_PI * ease(q); o.s = 1 - .45 * sin(2 * M_PI * q); }
        return o;
    }
    o.s = sc.fit;
    switch (style) {
        case 4: break;                                        // one wheel
        case 5: {                                             // double wheel
            NSInteger in = sc.n / 3;
            BOOL inner = k < in;
            r = inner ? R * .55 : R * 1.08;
            a = inner ? (double)k / MAX(in, 1) * 2 * M_PI - spin
                      : (double)(k - in) / MAX(sc.n - in, 1) * 2 * M_PI + spin;
            break; }
        case 6: r = R * (1.1 - .95 * k / n); a = k * .7 + spin * 1.5; o.s = .9 - .5 * k / n; break;
        case 7: a = base + (1 - pow(1 - p, 4)) * 8 * M_PI * sc.turns * d; break;
        case 8: r = R * (1 - .85 * sin(M_PI * p)); a = base + spin * 2; o.s = sc.fit * (.4 + .6 * r / R); break;
        case 9:                                               // bottom dial
            o.x = cx + sc.w * .44 * cos(a); o.y = sc.h - 40 + sc.w * .44 * sin(a); return o;
        case 10: case 23:                                     // 3D carousel, atom
            if (style == 10) {
                o.x = cx + R * cos(a); o.y = cy + R * .4 * sin(a);
                o.s = sc.fit * (1 + .45 * sin(a)); o.z = 100 * sin(a);
            } else {
                double ring = (k % 3) * 1.047, b = (double)(k / 3) / MAX(1, (sc.n + 2) / 3) * 2 * M_PI + spin * 1.6;
                double x = 60 * u * cos(b), y = 22 * u * sin(b);
                o.x = cx + x * cos(ring) - y * sin(ring); o.y = cy + x * sin(ring) + y * cos(ring);
                o.s = sc.fit * (.9 + .2 * sin(b));
            }
            return o;
        case 11: r = R * (1 + .28 * sin(t * 8)); break;       // pulse
        case 12: {                                            // tornado
            double f = k / n; a = k * 1.4 + t * 6 * d; r = (14 + 46 * f) * u;
            o.x = cx + r * cos(a); o.y = cy + (75 - 150 * f) * u + 10 * u * sin(a);
            o.s = sc.fit * (.9 + .4 * sin(a)); return o; }
        case 13: {                                            // heart
            double v = (double)k / n * 2 * M_PI + t * 1.2 * d, q = (3.4 + .3 * sin(t * 8)) * u;
            o.x = cx + q * 16 * pow(sin(v), 3);
            o.y = cy - q * (13 * cos(v) - 5 * cos(2 * v) - 2 * cos(3 * v) - cos(4 * v)); return o; }
        case 14: o.x = cx + 58 * u * sin(a); o.y = cy + 45 * u * sin(2 * a); return o;
        case 15: {                                            // galaxy
            r = (10 + (k / 2) * 68.0 / MAX(1, sc.n / 2)) * u;
            a = (k % 2) * M_PI + (k / 2) * 4.8 / MAX(1, sc.n / 2) + t * 4 * d;
            o.x = cx + r * cos(a); o.y = cy + r * sin(a); o.s = sc.fit * (.6 + r / (130 * u)); return o; }
        case 16: r = (k % 2 ? 26 : 60) * u * (1 + .15 * sin(t * 7)); o.s = sc.fit * (k % 2 ? .8 : 1.1); break;
        case 17: r = (46 + 16 * sin(k * 2.356 + t * 9)) * u; break;
        case 18: {                                            // DNA helix
            NSInteger row = k / 2, rows = MAX(1, (sc.n + 1) / 2);
            a = row * .8 + t * 4 * d + (k % 2) * M_PI;
            o.x = cx + 45 * u * cos(a); o.y = cy + ((row + .5) / rows - .5) * 200 * u;
            o.s = sc.fit * (.85 + .3 * sin(a)); o.z = 50 * sin(a); return o; }
        case 19: {                                            // globe
            double y = 1 - 2 * (k + .5) / n, q = sqrt(fmax(0, 1 - y * y));
            a = k * 2.4 + t * 3 * d;
            o.x = cx + 62 * u * q * cos(a); o.y = cy + 62 * u * y;
            o.s = sc.fit * (.9 + .4 * q * sin(a)); o.z = 100 * q * sin(a); return o; }
        case 20: {                                            // fountain
            double q = fmod(t * .7 + k / n, 1), side = ((k % 5) - 2) / 2.0;
            o.x = cx + side * 65 * u * q; o.y = cy + (100 - 700 * q * (1 - q) - 40 * q) * u;
            o.s = sc.fit * (.6 + .5 * (1 - q)); return o; }
        case 21: {                                            // spinning square
            double v = fmod(4.0 * k / n + t * .7, 4); int i = (int)v % 4; double f = v - (int)v;
            double c[4][2] = {{-1,-1},{1,-1},{1,1},{-1,1}};
            double x = (c[i][0] + (c[(i+1)%4][0] - c[i][0]) * f) * 42 * u;
            double y = (c[i][1] + (c[(i+1)%4][1] - c[i][1]) * f) * 42 * u;
            double g = t * 1.5 * d;
            o.x = cx + x * cos(g) - y * sin(g); o.y = cy + x * sin(g) + y * cos(g); return o; }
        case 22: {                                            // twin orbits
            NSInteger half = MAX(1, sc.n / 2);
            BOOL top = k < half;
            a = top ? (double)k / half * 2 * M_PI + t * 3 * d
                    : (double)(k - half) / MAX(1, sc.n - half) * 2 * M_PI - t * 3 * d;
            o.x = cx + 38 * u * cos(a); o.y = cy + (top ? -48 : 48) * u + 38 * u * sin(a); return o; }
    }
    o.x = cx + r * cos(a); o.y = cy + r * sin(a);
    return o;
}

static void runEffect(void) {
    CFPreferencesAppSynchronize(CW_DOMAIN);
    if (!pref(@"enabled", 1) || UIAccessibilityIsReduceMotionEnabled()) return;
    cancelEffect();

    NSMutableArray<UIView *> *icons = [NSMutableArray array];
    for (UIWindow *w in UIApplication.sharedApplication.windows)
        collect(w, icons, pref(@"dock", 1) != 0);
    NSInteger n = icons.count;
    if (!n) return;

    CGSize screen = UIScreen.mainScreen.bounds.size;
    Scene sc;
    sc.w = screen.width; sc.h = screen.height; sc.cx = sc.w / 2; sc.cy = sc.h / 2;
    sc.R = sc.w * .38; sc.u = sc.w / 160; sc.n = n;
    sc.turns = fmin(3, fmax(.5, pref(@"turns", 1)));
    sc.dir = pref(@"reverse", 0) ? -1 : 1;
    int style = (int)fmin(23, fmax(0, pref(@"style", 4)));
    int order = (int)pref(@"order", 0);
    BOOL fourSides = pref(@"sides", 0) != 0;
    double flyIn = fmin(2, fmax(.2, pref(@"flyin", .7)));
    double hold = fmin(5, fmax(.3, pref(@"duration", 1.5)));
    double gap = fmin(.3, fmax(0, pref(@"gap", .08)));
    double land = .4;
    double last = flyIn + hold + gap * (n - 1) + land;
    double total = last + .3;

    [icons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGPoint p = [a.superview convertPoint:a.center toView:nil];
        CGPoint q = [b.superview convertPoint:b.center toView:nil];
        double x, y;
        if (order == 1) {            // B: around the wheel
            x = atan2(p.x - sc.cx, sc.cy - p.y); y = atan2(q.x - sc.cx, sc.cy - q.y);
        } else {                     // A: top to bottom, left to right
            x = round(p.y / 20) * 10000 + p.x; y = round(q.y / 20) * 10000 + q.x;
        }
        return x < y ? NSOrderedAscending : (x > y ? NSOrderedDescending : NSOrderedSame);
    }];

    int frames = (int)ceil(total * 60);
    if (!animated) animated = [NSHashTable weakObjectsHashTable];

    [icons enumerateObjectsUsingBlock:^(UIView *v, NSUInteger k, BOOL *stop) {
        if (!v.superview) return;
        CGPoint home = [v.superview convertPoint:v.center toView:nil];
        Scene s = sc;
        s.fit = fmin(1, 2 * M_PI * s.R / (n * MAX(v.bounds.size.width, 40) * 1.05));
        CGPoint from = CGPointMake(home.x < s.cx ? -90 : s.w + 90, home.y);
        if (fourSides) {
            if (home.y < s.h * .25) from = CGPointMake(home.x, -90);
            else if (home.y > s.h * .72) from = CGPointMake(home.x, s.h + 90);
        }

        NSMutableArray *transforms = [NSMutableArray array];
        NSMutableArray *alphas = [NSMutableArray array];
        NSMutableArray *depths = [NSMutableArray array];
        CATransform3D base = v.layer.transform;
        double leave = flyIn + hold + gap * k;

        for (int i = 0; i <= frames; i++) {
            double t = total * i / frames;
            double in = ease((t - .02 * k * flyIn) / flyIn);
            double p = fmin(1, fmax(0, (t - flyIn) / hold));
            Pose o = shape(style, s, k, home, p, t);
            double out = fmin(1, fmax(0, (t - leave) / land));
            out *= out;

            double x = from.x + (o.x - from.x) * in;
            double y = from.y + (o.y - from.y) * in;
            double sz = 1 + (o.s - 1) * in;
            double rz = o.rz * (1 - out), ry = o.ry * (1 - out), z = o.z * in * (1 - out);
            x += (home.x - x) * out;
            y += (home.y - y) * out;
            sz += (1 - sz) * out;
            double hit = t - leave - land;            // small bounce on landing
            if (hit > 0 && hit < .25) sz = 1 + .35 * sin(M_PI * hit / .25);
            if (i == frames) { x = home.x; y = home.y; sz = 1; rz = ry = z = 0; }

            CGPoint local = [v.superview convertPoint:CGPointMake(x, y) fromView:nil];
            double dx = local.x - v.center.x, dy = local.y - v.center.y;
            // a NaN in a layer value crashes SpringBoard, so give up on this icon
            if (!isfinite(dx) || !isfinite(dy) || !isfinite(sz) || !isfinite(rz) || !isfinite(ry) || !isfinite(z)) return;
            CATransform3D m = CATransform3DIdentity;
            m.m34 = -1.0 / 500;
            m = CATransform3DTranslate(m, dx, dy, 0);
            m = CATransform3DRotate(m, rz, 0, 0, 1);
            m = CATransform3DRotate(m, ry, 0, 1, 0);
            m = CATransform3DScale(m, sz, sz, 1);
            [transforms addObject:[NSValue valueWithCATransform3D:CATransform3DConcat(base, m)]];
            [alphas addObject:@(v.layer.opacity)];
            [depths addObject:@(z)];
        }

        NSDictionary *tracks = @{@"cw.transform": @[@"transform", transforms],
                                 @"cw.opacity": @[@"opacity", alphas],
                                 @"cw.z": @[@"zPosition", depths]};
        [tracks enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSArray *track, BOOL *s2) {
            CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:track[0]];
            anim.values = track[1];
            anim.duration = total;
            [v.layer addAnimation:anim forKey:key];
        }];
        [animated addObject:v];
    }];
}

static BOOL appWasOpen = NO;

%hook SpringBoard
- (void)frontDisplayDidChange:(id)display {
    %orig;
    if (display) {
        cancelEffect();
        if ([display isKindOfClass:NSClassFromString(@"SBApplication")]) appWasOpen = YES;
        return;
    }
    if (!appWasOpen) return;
    appWasOpen = NO;
    CFPreferencesAppSynchronize(CW_DOMAIN);
    double delay = fmin(1, fmax(0, pref(@"delay", 0)));
    NSUInteger mine = generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (mine != generation) return;
        @try { runEffect(); }
        @catch (NSException *e) { NSLog(@"[CloseWheel] %@", e); }
    });
}
%end

// shortens Apple's own spring animations (close, and also open and switcher)
%hook SBFFluidBehaviorSettings
- (double)response {
    double original = %orig;
    if (!pref(@"enabled", 1) || !pref(@"instant", 1)) return original;
    return fmin(original, .08);
}
%end
