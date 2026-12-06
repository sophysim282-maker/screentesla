#import "SecondScreen.h"
#import <AVFoundation/AVFoundation.h>
#import <Network/Network.h>
#import "SLDisplayProtocol.h"

static NSString *const SLFillScreenKey = @"secondScreenFillsNotch";

@interface SecondScreenController () <UIGestureRecognizerDelegate>
@end

@implementation SecondScreenController {
    AVSampleBufferDisplayLayer *_videoLayer;
    UIView *_overlay; UILabel *_overlayLabel; UIButton *_fillButton;
    dispatch_queue_t _net;

    // net queue only
    nw_browser_t _browser;
    nw_connection_t _connection;
    uint64_t _generation;
    CMVideoFormatDescriptionRef _format;
    BOOL _waitingForKey;
    NSString *_manualHost;
    BOOL _closed;
    NSUInteger _frames;

    // main queue only
    CGSize _videoPixels;
    CGSize _lastHello;
    UITouch *_touch; CGPoint _touchStart; BOOL _pendingDown, _dragging;
    NSTimer *_holdTimer;
    BOOL _videoShown;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.view.multipleTouchEnabled = YES;
    _net = dispatch_queue_create("screenlink.secondscreen", DISPATCH_QUEUE_SERIAL);
    _videoLayer = [AVSampleBufferDisplayLayer new];
    _videoLayer.videoGravity = AVLayerVideoGravityResizeAspect;
    _videoLayer.backgroundColor = UIColor.blackColor.CGColor;
    [self.view.layer addSublayer:_videoLayer];
    [self buildOverlay];

    UIPanGestureRecognizer *scroll = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(scrolled:)];
    scroll.minimumNumberOfTouches = 2; scroll.maximumNumberOfTouches = 2; scroll.delegate = self;
    [self.view addGestureRecognizer:scroll];
    UITapGestureRecognizer *menu = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleOverlay)];
    menu.numberOfTouchesRequired = 3; menu.delegate = self;
    [self.view addGestureRecognizer:menu];

    [self say:@"Looking for your Mac…\nOn the Mac run: bash mac/run_sender.command\nBoth must be on the same Wi-Fi (or the Mac on this iPhone's hotspot)."];
    dispatch_async(_net, ^{ [self browse]; });
}

- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; UIApplication.sharedApplication.idleTimerDisabled = YES; }
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch { return ![touch.view isKindOfClass:UIControl.class]; }

#pragma mark Overlay

- (UIButton *)button:(NSString *)title action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18]; b.layer.cornerRadius = 10;
    b.contentEdgeInsets = UIEdgeInsetsMake(8, 14, 8, 14);
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)buildOverlay {
    _overlay = [UIView new]; _overlay.translatesAutoresizingMaskIntoConstraints = NO;
    _overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.72]; _overlay.layer.cornerRadius = 16;
    [self.view addSubview:_overlay];
    _overlayLabel = [UILabel new]; _overlayLabel.numberOfLines = 0; _overlayLabel.textColor = UIColor.whiteColor;
    _overlayLabel.font = [UIFont systemFontOfSize:15]; _overlayLabel.textAlignment = NSTextAlignmentCenter;
    _fillButton = [self button:@"" action:@selector(toggleFill)];
    [self updateFillTitle];
    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[[self button:@"Close" action:@selector(close)], [self button:@"Mac address…" action:@selector(askAddress)], _fillButton, [self button:@"Hide" action:@selector(toggleOverlay)]]];
    buttons.spacing = 8; buttons.distribution = UIStackViewDistributionFillProportionally;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_overlayLabel, buttons]];
    stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 14; stack.alignment = UIStackViewAlignmentCenter;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [_overlay addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_overlay.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor], [_overlay.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [_overlay.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:_overlay.topAnchor constant:16], [stack.bottomAnchor constraintEqualToAnchor:_overlay.bottomAnchor constant:-16],
        [stack.leadingAnchor constraintEqualToAnchor:_overlay.leadingAnchor constant:16], [stack.trailingAnchor constraintEqualToAnchor:_overlay.trailingAnchor constant:-16]]];
}

- (void)say:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_overlayLabel.text = [message stringByAppendingString:@"\n\nTap = click · drag = drag · hold = right-click\nTwo fingers = scroll · three-finger tap = this menu"];
        if (self.status) self.status([@"Second screen: " stringByAppendingString:message]);
        if (!self->_videoShown) self->_overlay.hidden = NO;
    });
}

- (void)toggleOverlay { _overlay.hidden = !_overlay.hidden; }

- (void)updateFillTitle {
    [_fillButton setTitle:[NSUserDefaults.standardUserDefaults boolForKey:SLFillScreenKey] ? @"Avoid notch" : @"Fill screen" forState:UIControlStateNormal];
}

- (void)toggleFill {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    [d setBool:![d boolForKey:SLFillScreenKey] forKey:SLFillScreenKey];
    [self updateFillTitle];
    [self.view setNeedsLayout];
}

- (void)askAddress {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Mac address" message:@"Type the IP address the Mac sender prints (for example 192.168.1.20). Leave empty to search automatically." preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeDecimalPad; field.placeholder = @"192.168.1.20";
        field.text = [NSUserDefaults.standardUserDefaults stringForKey:@"secondScreenHost"];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Connect" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        (void)a;
        NSString *host = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        [NSUserDefaults.standardUserDefaults setObject:host forKey:@"secondScreenHost"];
        dispatch_async(self->_net, ^{ self->_manualHost = host.length ? host : nil; [self disconnectAndRetry:NO]; });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)close {
    dispatch_sync(_net, ^{ self->_closed = YES; [self teardown]; });
    if (_format) { CFRelease(_format); _format = NULL; }
    UIApplication.sharedApplication.idleTimerDisabled = NO;
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark Layout and HELLO

- (CGRect)videoArea {
    CGRect bounds = self.view.bounds;
    if ([NSUserDefaults.standardUserDefaults boolForKey:SLFillScreenKey]) return bounds;
    return UIEdgeInsetsInsetRect(bounds, self.view.safeAreaInsets);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    _videoLayer.frame = [self videoArea];
    [CATransaction commit];
    [self sendHelloIfChanged];
}

- (CGSize)helloPixels {
    CGFloat scale = self.traitCollection.displayScale > 0 ? self.traitCollection.displayScale : 2;
    CGRect area = [self videoArea];
    return CGSizeMake(round(area.size.width * scale), round(area.size.height * scale));
}

- (void)sendHelloIfChanged {
    CGSize px = [self helloPixels];
    if (px.width < 200 || px.height < 200 || CGSizeEqualToSize(px, _lastHello)) return;
    _lastHello = px;
    dispatch_async(_net, ^{ [self sendHello:px]; });
}

// Net queue.
- (void)sendHello:(CGSize)px {
    uint8_t b[8]; sld_put32(b, (uint32_t)px.width); sld_put32(b + 4, (uint32_t)px.height);
    [self send:SLD_MSG_HELLO bytes:b length:8];
}

#pragma mark Network (net queue)

static nw_parameters_t TCPParameters(void) {
    return nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL, ^(nw_protocol_options_t tcp) {
        nw_tcp_options_set_no_delay(tcp, true);
    });
}

- (void)browse {
    if (_closed || _connection) return;
    if (_manualHost) {
        [self say:[NSString stringWithFormat:@"Connecting to %@…", _manualHost]];
        [self connect:nw_endpoint_create_host(_manualHost.UTF8String, SLD_PORT_STRING)];
        return;
    }
    if (_browser) return;
    nw_browser_t browser = nw_browser_create(nw_browse_descriptor_create_bonjour_service(SLD_SERVICE, NULL), TCPParameters());
    _browser = browser;
    nw_browser_set_queue(browser, _net);
    __weak SecondScreenController *weak = self;
    nw_browser_set_browse_results_changed_handler(browser, ^(nw_browse_result_t old, nw_browse_result_t now, bool complete) {
        (void)complete;
        SecondScreenController *s = weak; if (!s || s->_connection || !now) return;
        if (!(nw_browse_result_get_changes(old, now) & nw_browse_result_change_result_added)) return;
        nw_endpoint_t endpoint = nw_browse_result_copy_endpoint(now);
        const char *name = nw_endpoint_get_bonjour_service_name(endpoint);
        [s say:[NSString stringWithFormat:@"Found %s. Connecting…", name ?: "Mac"]];
        [s connect:endpoint];
    });
    nw_browser_set_state_changed_handler(browser, ^(nw_browser_state_t state, nw_error_t error) {
        SecondScreenController *s = weak; if (!s) return;
        if (state == nw_browser_state_failed || (state == nw_browser_state_waiting && error)) {
            [s say:@"Can't search the local network. Allow Local Network for ScreenLink in Settings > Privacy & Security > Local Network, or use \"Mac address…\"."];
        }
    });
    nw_browser_start(browser);
}

- (void)stopBrowsing {
    if (_browser) { nw_browser_cancel(_browser); _browser = nil; }
}

- (void)connect:(nw_endpoint_t)endpoint {
    [self stopBrowsing];
    nw_connection_t c = nw_connection_create(endpoint, TCPParameters());
    _connection = c; _waitingForKey = YES; _frames = 0;
    uint64_t generation = ++_generation;
    nw_connection_set_queue(c, _net);
    __weak SecondScreenController *weak = self;
    nw_connection_set_state_changed_handler(c, ^(nw_connection_state_t state, nw_error_t error) {
        SecondScreenController *s = weak; if (!s || s->_generation != generation) return;
        if (state == nw_connection_state_ready) {
            [s say:@"Connected. Waiting for the Mac picture…"];
            dispatch_async(dispatch_get_main_queue(), ^{
                s->_lastHello = CGSizeZero; [s sendHelloIfChanged];
            });
        } else if (state == nw_connection_state_waiting) {
            [s say:@"The Mac is not answering. Is the sender running, on the same network?"];
            [s disconnectAndRetry:YES];
        } else if (state == nw_connection_state_failed || state == nw_connection_state_cancelled) {
            if (state == nw_connection_state_failed) [s say:[NSString stringWithFormat:@"Disconnected (error %d). Reconnecting…", error ? nw_error_get_error_code(error) : 0]];
            [s disconnectAndRetry:YES];
        }
    });
    nw_connection_start(c);
    [self readFrom:c generation:generation];
}

- (void)teardown {
    _generation++;
    [self stopBrowsing];
    if (_connection) { nw_connection_cancel(_connection); _connection = nil; }
}

- (void)disconnectAndRetry:(BOOL)delay {
    [self teardown];
    dispatch_async(dispatch_get_main_queue(), ^{ self->_videoShown = NO; self->_overlay.hidden = NO; });
    if (_closed) return;
    uint64_t generation = _generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((delay ? 1.5 : 0) * NSEC_PER_SEC)), _net, ^{
        if (self->_generation == generation) [self browse];
    });
}

- (void)send:(uint8_t)type bytes:(const uint8_t *)bytes length:(uint32_t)length {
    nw_connection_t c = _connection; if (!c) return;
    uint8_t message[SLD_HEADER_SIZE + SLD_MAX_CONTROL_PAYLOAD];
    if (length > SLD_MAX_CONTROL_PAYLOAD) return;
    sld_write_header(message, type, length);
    if (length) memcpy(message + SLD_HEADER_SIZE, bytes, length);
    nw_connection_send(c, dispatch_data_create(message, SLD_HEADER_SIZE + length, NULL, DISPATCH_DATA_DESTRUCTOR_DEFAULT), NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t e) { (void)e; });
}

- (void)readFrom:(nw_connection_t)c generation:(uint64_t)generation {
    __weak SecondScreenController *weak = self;
    nw_connection_receive(c, SLD_HEADER_SIZE, SLD_HEADER_SIZE, ^(dispatch_data_t header, nw_content_context_t ctx, bool complete, nw_error_t error) {
        (void)ctx;
        SecondScreenController *s = weak; if (!s || s->_generation != generation) return;
        const void *raw = NULL; size_t size = 0;
        dispatch_data_t mapped = header ? dispatch_data_create_map(header, &raw, &size) : nil;
        if (error || !mapped || size != SLD_HEADER_SIZE) { if (complete || error) [s disconnectAndRetry:YES]; return; }
        uint8_t type; uint32_t length;
        if (sld_read_header(raw, SLD_MAX_PAYLOAD, &type, &length) != 0 || length == 0) { [s say:@"The Mac sent something unexpected. Reconnecting…"]; [s disconnectAndRetry:YES]; return; }
        nw_connection_receive(c, length, length, ^(dispatch_data_t body, nw_content_context_t ctx2, bool complete2, nw_error_t error2) {
            (void)ctx2;
            if (s->_generation != generation) return;
            const void *bytes = NULL; size_t n = 0;
            dispatch_data_t map = body ? dispatch_data_create_map(body, &bytes, &n) : nil;
            if (error2 || !map || n != length) { if (complete2 || error2) [s disconnectAndRetry:YES]; return; }
            [s handle:type bytes:bytes length:n];
            (void)map;
            [s readFrom:c generation:generation];
        });
    });
}

- (void)handle:(uint8_t)type bytes:(const uint8_t *)b length:(size_t)n {
    if (type == SLD_MSG_CONFIG) {
        const uint8_t *sps, *pps; uint16_t spsLen, ppsLen;
        if (sld_read_config(b, n, &sps, &spsLen, &pps, &ppsLen) != 0) return;
        const uint8_t *sets[2] = {sps, pps}; const size_t sizes[2] = {spsLen, ppsLen};
        CMVideoFormatDescriptionRef format = NULL;
        if (CMVideoFormatDescriptionCreateFromH264ParameterSets(NULL, 2, sets, sizes, 4, &format) != noErr) return;
        if (_format) CFRelease(_format);
        _format = format;
        CMVideoDimensions dims = CMVideoFormatDescriptionGetDimensions(format);
        dispatch_async(dispatch_get_main_queue(), ^{ self->_videoPixels = CGSizeMake(dims.width, dims.height); });
    } else if (type == SLD_MSG_FRAME && n > 1) {
        BOOL key = (b[0] & SLD_FRAME_KEY) != 0;
        if (!_format || (_waitingForKey && !key) || !sld_avcc_valid(b + 1, n - 1)) return;
        if (_videoLayer.status == AVQueuedSampleBufferRenderingStatusFailed) {
            [_videoLayer flush]; _waitingForKey = YES;
            [self send:SLD_MSG_KEYFRAME bytes:NULL length:0];
            if (!key) return;
        }
        _waitingForKey = NO;
        size_t length = n - 1;
        CMBlockBufferRef block = NULL; CMSampleBufferRef sample = NULL;
        if (CMBlockBufferCreateWithMemoryBlock(NULL, NULL, length, NULL, NULL, 0, length, kCMBlockBufferAssureMemoryNowFlag, &block) != kCMBlockBufferNoErr) return;
        CMBlockBufferReplaceDataBytes(b + 1, block, 0, length);
        OSStatus status = CMSampleBufferCreateReady(NULL, block, _format, 1, 0, NULL, 1, &length, &sample);
        CFRelease(block);
        if (status != noErr || !sample) return;
        CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sample, true);
        if (attachments && CFArrayGetCount(attachments)) CFDictionarySetValue((CFMutableDictionaryRef)CFArrayGetValueAtIndex(attachments, 0), kCMSampleAttachmentKey_DisplayImmediately, kCFBooleanTrue);
        [_videoLayer enqueueSampleBuffer:sample];
        CFRelease(sample);
        if (++_frames == 1) dispatch_async(dispatch_get_main_queue(), ^{
            self->_videoShown = YES; self->_overlay.hidden = YES;
            if (self.status) self.status(@"Second screen: video is showing.");
        });
    }
}

#pragma mark Touch → mouse (main queue)

- (BOOL)normalise:(CGPoint)point x:(uint16_t *)x y:(uint16_t *)y {
    if (_videoPixels.width <= 0) return NO;
    CGRect shown = AVMakeRectWithAspectRatioInsideRect(_videoPixels, _videoLayer.frame);
    if (CGRectIsEmpty(shown)) return NO;
    *x = sld_normalise((point.x - shown.origin.x) / shown.size.width);
    *y = sld_normalise((point.y - shown.origin.y) / shown.size.height);
    return YES;
}

- (void)pointer:(uint8_t)phase at:(CGPoint)point {
    uint16_t x, y;
    if (![self normalise:point x:&x y:&y]) return;
    uint8_t b[5] = {phase}; sld_put16(b + 1, x); sld_put16(b + 3, y);
    NSData *payload = [NSData dataWithBytes:b length:sizeof b];
    dispatch_async(_net, ^{ [self send:SLD_MSG_POINTER bytes:payload.bytes length:(uint32_t)payload.length]; });
}

- (void)resetTouch {
    [_holdTimer invalidate]; _holdTimer = nil;
    _touch = nil; _pendingDown = NO; _dragging = NO;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (event.allTouches.count > 1) {
        // A second finger means scroll: abandon a tap that never started, finish a drag that did.
        if (_dragging) [self pointer:SLD_POINTER_UP at:[_touch locationInView:self.view]];
        [self resetTouch]; return;
    }
    if (_touch) return;
    _touch = touches.anyObject; _touchStart = [_touch locationInView:self.view]; _pendingDown = YES;
    __weak SecondScreenController *weak = self;
    _holdTimer = [NSTimer scheduledTimerWithTimeInterval:0.6 repeats:NO block:^(NSTimer *t) {
        (void)t;
        SecondScreenController *s = weak; if (!s || !s->_pendingDown) return;
        [s pointer:SLD_POINTER_RIGHT_CLICK at:s->_touchStart];
        s->_pendingDown = NO; s->_touch = nil;
    }];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (!_touch || ![touches containsObject:_touch]) return;
    CGPoint p = [_touch locationInView:self.view];
    if (_pendingDown && hypot(p.x - _touchStart.x, p.y - _touchStart.y) > 8) {
        [_holdTimer invalidate]; _holdTimer = nil;
        [self pointer:SLD_POINTER_DOWN at:_touchStart];
        _pendingDown = NO; _dragging = YES;
    }
    if (_dragging) [self pointer:SLD_POINTER_MOVE at:p];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (!_touch || ![touches containsObject:_touch]) return;
    CGPoint p = [_touch locationInView:self.view];
    if (_pendingDown) { [self pointer:SLD_POINTER_DOWN at:_touchStart]; [self pointer:SLD_POINTER_UP at:_touchStart]; }
    else if (_dragging) [self pointer:SLD_POINTER_UP at:p];
    [self resetTouch];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    if (!_touch || ![touches containsObject:_touch]) return;
    if (_dragging) [self pointer:SLD_POINTER_UP at:[_touch locationInView:self.view]];
    [self resetTouch];
}

- (void)scrolled:(UIPanGestureRecognizer *)pan {
    if (pan.state != UIGestureRecognizerStateChanged || _videoPixels.width <= 0) return;
    CGPoint t = [pan translationInView:self.view];
    [pan setTranslation:CGPointZero inView:self.view];
    CGRect shown = AVMakeRectWithAspectRatioInsideRect(_videoPixels, _videoLayer.frame);
    if (shown.size.width <= 0) return;
    double macPointsPerPhonePoint = (_videoPixels.width / 2.0) / shown.size.width;
    int32_t dx = (int32_t)lround(t.x * macPointsPerPhonePoint), dy = (int32_t)lround(t.y * macPointsPerPhonePoint);
    if (!dx && !dy) return;
    uint8_t b[8]; sld_put32(b, (uint32_t)dx); sld_put32(b + 4, (uint32_t)dy);
    NSData *payload = [NSData dataWithBytes:b length:sizeof b];
    dispatch_async(_net, ^{ [self send:SLD_MSG_SCROLL bytes:payload.bytes length:(uint32_t)payload.length]; });
}

@end
