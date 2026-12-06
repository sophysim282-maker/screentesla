// ScreenLink Mac sender: adds a virtual display sized for the connected iPhone,
// captures it with ScreenCaptureKit, encodes H.264 with VideoToolbox and sends it
// to the iPhone app's "Mac second screen" mode. Touches on the phone become mouse
// events on that display.
//
// Build/run: bash mac/run_sender.command   (see README "Mac second screen")
#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <CoreMedia/CoreMedia.h>
#import <Network/Network.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>
#import <arpa/inet.h>
#import <ifaddrs.h>
#import <net/if.h>
#import <stdatomic.h>
#import "SLDisplayProtocol.h"

#pragma mark - Private CoreGraphics virtual display API (macOS 11+, used by DeskPad, Chromium, BetterDisplay)

@class CGVirtualDisplay;
@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) dispatch_queue_t queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int vendorID;
@property(nonatomic) unsigned int serialNum;
@property(copy, nonatomic) void (^terminationHandler)(id, CGVirtualDisplay *);
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)refreshRate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic) unsigned int hiDPI;
@property(retain, nonatomic) NSArray *modes;
@end
@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

static NSStatusItem *gStatusItem;
static NSMenuItem *gStatusLine;

/// "ScreenLink Sender" when launched as the double-click app, otherwise the terminal running it.
static NSString *PermissionOwner(void) {
    return [NSBundle.mainBundle.bundlePath hasSuffix:@".app"] ? @"ScreenLink Sender" : @"Terminal";
}

static void Log(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void Log(NSString *format, ...) {
    va_list args; va_start(args, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"HH:mm:ss";
    printf("%s  %s\n", [f stringFromDate:NSDate.date].UTF8String, line.UTF8String); fflush(stdout);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gStatusLine) return;
        NSString *shown = line.length > 90 ? [[line substringToIndex:88] stringByAppendingString:@"…"] : line;
        gStatusLine.title = shown; gStatusLine.toolTip = line;
    });
}

static void CopyData(dispatch_data_t data, uint8_t *out, size_t length) {
    __block size_t at = 0;
    dispatch_data_apply(data, ^bool(dispatch_data_t region, size_t offset, const void *buffer, size_t size) {
        (void)region; (void)offset;
        size_t n = MIN(size, length - at); memcpy(out + at, buffer, n); at += n; return at < length;
    });
}

#pragma mark - Options

typedef struct { double divisor; int bitrateMbps; int fps; BOOL followMenuTextSize; } SenderOptions;

/// Divisor for the text size chosen in the menu bar, or 0 when none was chosen.
static double SavedTextDivisor(void) {
    NSDictionary *sizes = @{@"small": @2.0, @"medium": @2.5, @"large": @3.0};
    return [sizes[[NSUserDefaults.standardUserDefaults stringForKey:@"text"] ?: @""] doubleValue];
}

static void PrintUsage(void) {
    printf("Usage: screenlink-sender [--text small|medium|large] [--bitrate MBPS] [--fps 30|60]\n"
           "  --text     how big Mac text looks on the phone (default medium)\n"
           "  --bitrate  H.264 bitrate in megabits per second (default 12)\n"
           "  --fps      frames per second (default 60)\n");
}

static BOOL ParseOptions(int argc, const char **argv, SenderOptions *o) {
    o->divisor = 2.5; o->bitrateMbps = 12; o->fps = 60; o->followMenuTextSize = YES;
    for (int i = 1; i < argc; i++) {
        if (strncmp(argv[i], "-psn", 4) == 0 || strncmp(argv[i], "-NS", 3) == 0) { if (strncmp(argv[i], "-NS", 3) == 0) i++; continue; } // Finder/Xcode launch arguments
        NSString *arg = @(argv[i]); NSString *value = i + 1 < argc ? @(argv[i + 1]) : nil;
        if ([arg isEqualToString:@"--text"] && value) {
            NSDictionary *sizes = @{@"small": @2.0, @"medium": @2.5, @"large": @3.0};
            if (!sizes[value]) return NO;
            o->divisor = [sizes[value] doubleValue]; o->followMenuTextSize = NO; i++;
        } else if ([arg isEqualToString:@"--bitrate"] && value) {
            o->bitrateMbps = MAX(2, MIN(60, value.intValue)); i++;
        } else if ([arg isEqualToString:@"--fps"] && value) {
            o->fps = value.intValue >= 45 ? 60 : 30; i++;
        } else return NO;
    }
    return YES;
}

#pragma mark - Sender

@interface Sender : NSObject <SCStreamOutput, SCStreamDelegate>
- (instancetype)initWithOptions:(SenderOptions)options;
- (void)start;
- (void)shutdown;
@end

@implementation Sender {
    SenderOptions _options;
    dispatch_queue_t _net, _capture;
    nw_listener_t _listener;
    nw_connection_t _connection;
    size_t _inflight;               // bytes queued on _connection (net queue only)
    BOOL _waitingForKey;            // dropped a frame; send nothing until a keyframe (net queue only)
    atomic_bool _forceKey;
    uint64_t _connectionGeneration; // net queue only

    // main queue only
    CGVirtualDisplay *_display;
    unsigned _maxPixels;
    unsigned _pointsW, _pointsH;
    SCStream *_stream;
    uint64_t _captureGeneration;
    dispatch_block_t _pendingTeardown;
    NSTimeInterval _lastDownTime; CGPoint _lastDownPoint; int64_t _clickState;
    BOOL _accessibilityWarned;

    // capture queue only
    VTCompressionSessionRef _encoder;
    int32_t _encoderW, _encoderH;
    CVPixelBufferRef _lastPixel;
}

- (instancetype)initWithOptions:(SenderOptions)options {
    if ((self = [super init])) {
        _options = options;
        _net = dispatch_queue_create("screenlink.net", DISPATCH_QUEUE_SERIAL);
        _capture = dispatch_queue_create("screenlink.capture", DISPATCH_QUEUE_SERIAL);
        atomic_init(&_forceKey, true);
    }
    return self;
}

#pragma mark Network

static nw_parameters_t TCPParameters(void) {
    return nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL, ^(nw_protocol_options_t tcp) {
        nw_tcp_options_set_no_delay(tcp, true);
    });
}

- (void)start {
    if (!NSClassFromString(@"CGVirtualDisplay")) {
        Log(@"This macOS has no virtual display support (needs macOS 13 or newer).");
        exit(1);
    }
    NSDictionary *prompt = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
    if (!AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)prompt))
        Log(@"Touch control needs Accessibility permission: System Settings > Privacy & Security > Accessibility > enable %@, then quit and reopen it. Video works without it.", PermissionOwner());

    nw_parameters_t params = TCPParameters();
    nw_parameters_set_reuse_local_address(params, true);
    _listener = nw_listener_create_with_port(SLD_PORT_STRING, params);
    if (!_listener) { Log(@"Could not open port %s.", SLD_PORT_STRING); exit(1); }
    NSString *name = [NSString stringWithFormat:@"%@", NSHost.currentHost.localizedName ?: @"Mac"];
    nw_listener_set_advertise_descriptor(_listener, nw_advertise_descriptor_create_bonjour_service(name.UTF8String, SLD_SERVICE, NULL));
    nw_listener_set_queue(_listener, _net);
    nw_listener_set_state_changed_handler(_listener, ^(nw_listener_state_t state, nw_error_t error) {
        if (state == nw_listener_state_ready) {
            Log(@"Waiting for the iPhone. Open ScreenLink on the phone and tap \"Use as Mac second screen\".");
            Log(@"Both devices must be on the same Wi-Fi (or the Mac on the iPhone's hotspot). Manual address: %@", [Sender addresses]);
        } else if (state == nw_listener_state_failed) {
            Log(@"Listener failed (error %d). Is another sender already running?", error ? nw_error_get_error_code(error) : 0);
            exit(1);
        }
    });
    __weak Sender *weak = self;
    nw_listener_set_new_connection_handler(_listener, ^(nw_connection_t connection) { [weak adopt:connection]; });
    nw_listener_start(_listener);
}

+ (NSString *)addresses {
    struct ifaddrs *head = NULL; NSMutableArray *list = [NSMutableArray array];
    if (getifaddrs(&head) == 0) {
        for (struct ifaddrs *p = head; p; p = p->ifa_next) {
            if (!p->ifa_addr || p->ifa_addr->sa_family != AF_INET || !(p->ifa_flags & IFF_UP) || (p->ifa_flags & IFF_LOOPBACK)) continue;
            char host[INET_ADDRSTRLEN];
            if (inet_ntop(AF_INET, &((struct sockaddr_in *)(void *)p->ifa_addr)->sin_addr, host, sizeof host))
                [list addObject:[NSString stringWithFormat:@"%s (%s)", host, p->ifa_name]];
        }
        freeifaddrs(head);
    }
    return list.count ? [list componentsJoinedByString:@", "] : @"none found";
}

// Net queue.
- (void)adopt:(nw_connection_t)connection {
    if (_connection) { Log(@"A new iPhone connected; replacing the previous one."); nw_connection_cancel(_connection); }
    _connection = connection; _inflight = 0; _waitingForKey = YES;
    uint64_t generation = ++_connectionGeneration;
    nw_connection_set_queue(connection, _net);
    __weak Sender *weak = self;
    nw_connection_set_state_changed_handler(connection, ^(nw_connection_state_t state, nw_error_t error) {
        Sender *s = weak; if (!s) return;
        if (state == nw_connection_state_ready) {
            Log(@"iPhone connected.");
            dispatch_async(dispatch_get_main_queue(), ^{ [s cancelTeardown]; });
        } else if (state == nw_connection_state_failed || state == nw_connection_state_cancelled) {
            if (s->_connectionGeneration != generation) return;
            s->_connection = nil;
            Log(@"iPhone disconnected%@.", error ? [NSString stringWithFormat:@" (error %d)", nw_error_get_error_code(error)] : @"");
            dispatch_async(dispatch_get_main_queue(), ^{ [s scheduleTeardown]; });
        }
    });
    nw_connection_start(connection);
    [self readFrom:connection];
}

- (void)readFrom:(nw_connection_t)connection {
    __weak Sender *weak = self;
    nw_connection_receive(connection, SLD_HEADER_SIZE, SLD_HEADER_SIZE, ^(dispatch_data_t header, nw_content_context_t ctx, bool complete, nw_error_t error) {
        (void)ctx;
        Sender *s = weak; if (!s) return;
        if (error || !header || dispatch_data_get_size(header) != SLD_HEADER_SIZE) { if (complete || error) nw_connection_cancel(connection); return; }
        uint8_t raw[SLD_HEADER_SIZE]; uint8_t type; uint32_t length;
        CopyData(header, raw, SLD_HEADER_SIZE);
        if (sld_read_header(raw, SLD_MAX_CONTROL_PAYLOAD, &type, &length) != 0) { Log(@"Bad message from iPhone; disconnecting."); nw_connection_cancel(connection); return; }
        if (length == 0) { [s handle:type bytes:NULL length:0]; [s readFrom:connection]; return; }
        nw_connection_receive(connection, length, length, ^(dispatch_data_t body, nw_content_context_t ctx2, bool complete2, nw_error_t error2) {
            (void)ctx2;
            if (error2 || !body || dispatch_data_get_size(body) != length) { if (complete2 || error2) nw_connection_cancel(connection); return; }
            uint8_t bytes[SLD_MAX_CONTROL_PAYLOAD]; CopyData(body, bytes, length);
            [s handle:type bytes:bytes length:length];
            [s readFrom:connection];
        });
    });
}

// Net queue.
- (void)handle:(uint8_t)type bytes:(const uint8_t *)b length:(uint32_t)length {
    if (type == SLD_MSG_HELLO && length >= 8) {
        uint32_t w = sld_get32(b), h = sld_get32(b + 4);
        if (w < 200 || h < 200 || w > 8000 || h > 8000) { Log(@"Ignoring odd phone size %ux%u.", w, h); return; }
        dispatch_async(dispatch_get_main_queue(), ^{ [self configureForPhoneWidth:w height:h]; });
    } else if (type == SLD_MSG_POINTER && length >= 5) {
        uint8_t phase = b[0]; double x = sld_get16(b + 1) / 65535.0, y = sld_get16(b + 3) / 65535.0;
        dispatch_async(dispatch_get_main_queue(), ^{ [self pointer:phase x:x y:y]; });
    } else if (type == SLD_MSG_SCROLL && length >= 8) {
        int32_t dx = (int32_t)sld_get32(b), dy = (int32_t)sld_get32(b + 4);
        dispatch_async(dispatch_get_main_queue(), ^{ [self scrollX:dx y:dy]; });
    } else if (type == SLD_MSG_KEYFRAME) {
        [self requestKeyframe];
    }
}

// Any queue: payloads are dispatched to the net queue in order.
- (void)sendConfig:(NSData *)config frame:(NSData *)frame key:(BOOL)key {
    dispatch_async(_net, ^{
        nw_connection_t c = self->_connection; if (!c) return;
        if (!key && (self->_waitingForKey || self->_inflight > 3 * 1024 * 1024)) {
            if (!self->_waitingForKey) Log(@"Network is slow; skipping frames until it catches up.");
            self->_waitingForKey = YES;
            return;
        }
        if (key && self->_inflight > 12 * 1024 * 1024) { [self requestKeyframeLater]; return; }
        if (key) {
            if (self->_waitingForKey && self->_inflight > 0) { [self requestKeyframeLater]; return; }
            self->_waitingForKey = NO;
            if (config) [self send:SLD_MSG_CONFIG payload:config on:c];
        }
        [self send:SLD_MSG_FRAME payload:frame on:c];
    });
}

// Net queue.
- (void)send:(uint8_t)type payload:(NSData *)payload on:(nw_connection_t)c {
    NSMutableData *message = [NSMutableData dataWithLength:SLD_HEADER_SIZE];
    sld_write_header(message.mutableBytes, type, (uint32_t)payload.length);
    [message appendData:payload];
    size_t size = message.length;
    dispatch_data_t data = dispatch_data_create(message.bytes, size, _net, ^{ (void)message; });
    _inflight += size;
    uint64_t generation = _connectionGeneration;
    nw_connection_send(c, data, NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t error) {
        (void)error;
        if (self->_connectionGeneration == generation) self->_inflight -= MIN(self->_inflight, size);
    });
}

- (void)requestKeyframe {
    atomic_store(&_forceKey, true);
    dispatch_async(_capture, ^{ if (self->_lastPixel) [self encode:self->_lastPixel time:CMClockGetTime(CMClockGetHostTimeClock())]; });
}

- (void)requestKeyframeLater {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), _net, ^{ [self requestKeyframe]; });
}

#pragma mark Virtual display (main queue)

- (void)configureForPhoneWidth:(uint32_t)w height:(uint32_t)h {
    [self cancelTeardown];
    if (_options.followMenuTextSize && SavedTextDivisor() > 0) _options.divisor = SavedTextDivisor();
    unsigned pw = ((unsigned)lround(w / _options.divisor)) & ~1u, ph = ((unsigned)lround(h / _options.divisor)) & ~1u;
    pw = MAX(pw, 320u); ph = MAX(ph, 240u);
    if (_display && pw == _pointsW && ph == _pointsH) { [self requestKeyframe]; return; }
    _pointsW = pw; _pointsH = ph;
    unsigned needed = 2 * MAX(pw, ph);
    if (!_display || needed > _maxPixels) {
        [self stopCapture];
        _display = nil;
        CGVirtualDisplayDescriptor *descriptor = [[NSClassFromString(@"CGVirtualDisplayDescriptor") alloc] init];
        descriptor.queue = dispatch_get_main_queue();
        descriptor.name = @"iPhone (ScreenLink)";
        _maxPixels = MAX(needed, 2400u);
        descriptor.maxPixelsWide = _maxPixels; descriptor.maxPixelsHigh = _maxPixels;
        double mmPerPixel = 25.4 / 460.0; // close to an iPhone panel; only affects reported physical size
        descriptor.sizeInMillimeters = CGSizeMake(w * mmPerPixel, h * mmPerPixel);
        descriptor.vendorID = 0x5343; descriptor.productID = 0x4c4b; descriptor.serialNum = 1;
        __weak Sender *weak = self;
        descriptor.terminationHandler = ^(id a, CGVirtualDisplay *d) { (void)a; (void)d; Log(@"macOS removed the virtual display."); Sender *s = weak; if (s) s->_display = nil; };
        _display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:descriptor];
        if (!_display) { Log(@"macOS refused to create a virtual display."); return; }
    }
    CGVirtualDisplaySettings *settings = [[NSClassFromString(@"CGVirtualDisplaySettings") alloc] init];
    settings.hiDPI = 1;
    settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:pw height:ph refreshRate:_options.fps]];
    if (![_display applySettings:settings]) { Log(@"Could not apply display size %ux%u.", pw, ph); return; }
    Log(@"Second screen ready: %ux%u points (phone area %ux%u pixels). Arrange it in System Settings > Displays.", pw, ph, w, h);
    [self startCapture];
}

- (void)scheduleTeardown {
    [self cancelTeardown];
    __weak Sender *weak = self;
    _pendingTeardown = dispatch_block_create(0, ^{
        Sender *s = weak; if (!s) return;
        s->_pendingTeardown = nil;
        if (!s->_display) return;
        Log(@"Phone gone for 10 seconds: removing the virtual display so windows return to your Mac screen.");
        [s stopCapture]; s->_display = nil; s->_pointsW = s->_pointsH = 0;
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), dispatch_get_main_queue(), _pendingTeardown);
}

- (void)cancelTeardown {
    if (_pendingTeardown) { dispatch_block_cancel(_pendingTeardown); _pendingTeardown = nil; }
}

- (void)shutdown {
    [self stopCapture];
    _display = nil;
    if (_listener) nw_listener_cancel(_listener);
}

#pragma mark Capture (main queue)

- (void)startCapture {
    [self stopCapture];
    uint64_t generation = ++_captureGeneration;
    [self findDisplayAttempt:0 generation:generation];
}

- (void)findDisplayAttempt:(int)attempt generation:(uint64_t)generation {
    if (generation != _captureGeneration || !_display) return;
    CGDirectDisplayID wanted = _display.displayID;
    [SCShareableContent getShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != self->_captureGeneration) return;
            if (error) {
                Log(@"Screen recording is not allowed yet: System Settings > Privacy & Security > Screen & System Audio Recording > enable %@, then quit and reopen it. (%@)", PermissionOwner(), error.localizedDescription);
                return;
            }
            SCDisplay *match = nil;
            for (SCDisplay *d in content.displays) if (d.displayID == wanted) match = d;
            if (!match || (unsigned)match.width != self->_pointsW) {
                if (attempt < 40) {
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [self findDisplayAttempt:attempt + 1 generation:generation]; });
                } else Log(@"The virtual display did not appear for capture.");
                return;
            }
            [self captureDisplay:match];
        });
    }];
}

- (void)captureDisplay:(SCDisplay *)display {
    SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:display excludingWindows:@[]];
    SCStreamConfiguration *config = [SCStreamConfiguration new];
    config.width = _pointsW * 2; config.height = _pointsH * 2;
    config.minimumFrameInterval = CMTimeMake(1, _options.fps);
    config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
    config.queueDepth = 5;
    config.showsCursor = YES;
    SCStream *stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
    NSError *error = nil;
    if (![stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:_capture error:&error]) { Log(@"Capture setup failed: %@", error.localizedDescription); return; }
    _stream = stream;
    [stream startCaptureWithCompletionHandler:^(NSError *startError) {
        if (startError) Log(@"Capture failed to start: %@", startError.localizedDescription);
        else Log(@"Streaming %ux%u pixels at up to %d fps, %d Mbps.", (unsigned)config.width, (unsigned)config.height, self->_options.fps, self->_options.bitrateMbps);
    }];
    [self requestKeyframe];
}

- (void)stopCapture {
    _captureGeneration++;
    dispatch_async(_capture, ^{ if (self->_lastPixel) { CVPixelBufferRelease(self->_lastPixel); self->_lastPixel = NULL; } });
    if (_stream) { [_stream stopCaptureWithCompletionHandler:^(NSError *e) { (void)e; }]; _stream = nil; }
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (stream != self->_stream) return;
        Log(@"Capture stopped: %@. Restarting.", error.localizedDescription);
        self->_stream = nil;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (self->_display && !self->_stream) [self startCapture]; });
    });
}

// Capture queue.
- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer ofType:(SCStreamOutputType)type {
    (void)stream;
    if (type != SCStreamOutputTypeScreen || !CMSampleBufferIsValid(sampleBuffer)) return;
    CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, false);
    if (!attachments || CFArrayGetCount(attachments) == 0) return;
    NSDictionary *info = (__bridge NSDictionary *)CFArrayGetValueAtIndex(attachments, 0);
    if ([info[SCStreamFrameInfoStatus] integerValue] != SCFrameStatusComplete) return; // idle or blank: keep the last picture
    CVPixelBufferRef pixel = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pixel) return;
    CVPixelBufferRetain(pixel);
    if (_lastPixel) CVPixelBufferRelease(_lastPixel);
    _lastPixel = pixel;
    [self encode:pixel time:CMSampleBufferGetPresentationTimeStamp(sampleBuffer)];
}

#pragma mark Encoding (capture queue)

static void Encoded(void *ref, void *frameRef, OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef sample) {
    (void)frameRef; (void)flags;
    if (status != noErr || !sample || !CMSampleBufferDataIsReady(sample)) return;
    Sender *s = (__bridge Sender *)ref;
    BOOL key = YES;
    CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sample, false);
    if (attachments && CFArrayGetCount(attachments) > 0) {
        CFDictionaryRef a = CFArrayGetValueAtIndex(attachments, 0);
        CFBooleanRef notSync = NULL;
        if (CFDictionaryGetValueIfPresent(a, kCMSampleAttachmentKey_NotSync, (const void **)&notSync) && notSync) key = !CFBooleanGetValue(notSync);
    }
    NSData *config = nil;
    if (key) {
        CMFormatDescriptionRef format = CMSampleBufferGetFormatDescription(sample);
        const uint8_t *sps = NULL, *pps = NULL; size_t spsLen = 0, ppsLen = 0, count = 0; int nalHeader = 0;
        if (CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, 0, &sps, &spsLen, &count, &nalHeader) != noErr ||
            CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, 1, &pps, &ppsLen, NULL, NULL) != noErr || nalHeader != 4 || spsLen > 1000 || ppsLen > 1000) {
            Log(@"Unexpected encoder output format; skipping keyframe."); return;
        }
        uint8_t buffer[2100];
        size_t n = sld_write_config(buffer, sizeof buffer, sps, (uint16_t)spsLen, pps, (uint16_t)ppsLen);
        if (!n) return;
        config = [NSData dataWithBytes:buffer length:n];
    }
    CMBlockBufferRef block = CMSampleBufferGetDataBuffer(sample);
    size_t length = CMBlockBufferGetDataLength(block);
    if (length == 0 || length + 1 > SLD_MAX_PAYLOAD) return;
    NSMutableData *frame = [NSMutableData dataWithLength:length + 1];
    uint8_t *bytes = frame.mutableBytes; bytes[0] = key ? SLD_FRAME_KEY : 0;
    if (CMBlockBufferCopyDataBytes(block, 0, length, bytes + 1) != kCMBlockBufferNoErr) return;
    [s sendConfig:config frame:frame key:key];
}

static void SetProperty(VTCompressionSessionRef session, CFStringRef key, CFTypeRef value) {
    OSStatus status = VTSessionSetProperty(session, key, value);
    if (status != noErr) Log(@"Encoder ignored %@ (%d).", (__bridge NSString *)key, (int)status);
}

- (BOOL)prepareEncoderWidth:(int32_t)w height:(int32_t)h {
    if (_encoder && w == _encoderW && h == _encoderH) return YES;
    if (_encoder) { VTCompressionSessionInvalidate(_encoder); CFRelease(_encoder); _encoder = NULL; }
    NSDictionary *lowLatency = @{(__bridge NSString *)kVTVideoEncoderSpecification_EnableLowLatencyRateControl: @YES};
    BOOL low = YES;
    OSStatus status = VTCompressionSessionCreate(NULL, w, h, kCMVideoCodecType_H264, (__bridge CFDictionaryRef)lowLatency, NULL, NULL, Encoded, (__bridge void *)self, &_encoder);
    if (status != noErr) {
        low = NO;
        status = VTCompressionSessionCreate(NULL, w, h, kCMVideoCodecType_H264, NULL, NULL, NULL, Encoded, (__bridge void *)self, &_encoder);
    }
    if (status != noErr) { Log(@"Could not create the H.264 encoder (%d).", (int)status); _encoder = NULL; return NO; }
    int bitrate = _options.bitrateMbps * 1000000;
    SetProperty(_encoder, kVTCompressionPropertyKey_RealTime, kCFBooleanTrue);
    SetProperty(_encoder, kVTCompressionPropertyKey_ProfileLevel, low ? kVTProfileLevel_H264_ConstrainedHigh_AutoLevel : kVTProfileLevel_H264_High_AutoLevel);
    SetProperty(_encoder, kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse);
    SetProperty(_encoder, kVTCompressionPropertyKey_AverageBitRate, (__bridge CFNumberRef)@(bitrate));
    SetProperty(_encoder, kVTCompressionPropertyKey_ExpectedFrameRate, (__bridge CFNumberRef)@(_options.fps));
    SetProperty(_encoder, kVTCompressionPropertyKey_MaxKeyFrameInterval, (__bridge CFNumberRef)@(_options.fps * 4));
    SetProperty(_encoder, kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, (__bridge CFNumberRef)@4);
    if (!low) SetProperty(_encoder, kVTCompressionPropertyKey_DataRateLimits, (__bridge CFArrayRef)@[@(bitrate / 8 * 3 / 2), @1]);
    VTCompressionSessionPrepareToEncodeFrames(_encoder);
    _encoderW = w; _encoderH = h;
    atomic_store(&_forceKey, true);
    Log(@"H.264 encoder ready (%dx%d%@).", w, h, low ? @", low-latency" : @"");
    return YES;
}

- (void)encode:(CVPixelBufferRef)pixel time:(CMTime)time {
    if (![self prepareEncoderWidth:(int32_t)CVPixelBufferGetWidth(pixel) height:(int32_t)CVPixelBufferGetHeight(pixel)]) return;
    NSDictionary *props = atomic_exchange(&_forceKey, false) ? @{(__bridge NSString *)kVTEncodeFrameOptionKey_ForceKeyFrame: @YES} : nil;
    VTCompressionSessionEncodeFrame(_encoder, pixel, time, kCMTimeInvalid, (__bridge CFDictionaryRef)props, NULL, NULL);
}

#pragma mark Input (main queue)

- (BOOL)pointOnDisplayX:(double)x y:(double)y out:(CGPoint *)out {
    if (!_display) return NO;
    if (!AXIsProcessTrusted()) {
        if (!_accessibilityWarned) Log(@"Touch ignored: enable %@ in System Settings > Privacy & Security > Accessibility, then quit and reopen it.", PermissionOwner());
        _accessibilityWarned = YES; return NO;
    }
    CGRect b = CGDisplayBounds(_display.displayID);
    if (CGRectIsEmpty(b)) return NO;
    *out = CGPointMake(b.origin.x + MIN(x * b.size.width, b.size.width - 1), b.origin.y + MIN(y * b.size.height, b.size.height - 1));
    return YES;
}

static void PostMouse(CGEventType type, CGPoint p, CGMouseButton button, int64_t clicks) {
    CGEventRef e = CGEventCreateMouseEvent(NULL, type, p, button);
    if (!e) return;
    if (clicks > 0) CGEventSetIntegerValueField(e, kCGMouseEventClickState, clicks);
    CGEventPost(kCGHIDEventTap, e); CFRelease(e);
}

- (void)pointer:(uint8_t)phase x:(double)x y:(double)y {
    CGPoint p;
    if (![self pointOnDisplayX:x y:y out:&p]) return;
    if (phase == SLD_POINTER_DOWN) {
        NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
        BOOL near = hypot(p.x - _lastDownPoint.x, p.y - _lastDownPoint.y) < 8;
        _clickState = (now - _lastDownTime < NSEvent.doubleClickInterval && near) ? MIN(_clickState + 1, 3) : 1;
        _lastDownTime = now; _lastDownPoint = p;
        PostMouse(kCGEventMouseMoved, p, kCGMouseButtonLeft, 0);
        PostMouse(kCGEventLeftMouseDown, p, kCGMouseButtonLeft, _clickState);
    } else if (phase == SLD_POINTER_MOVE) {
        PostMouse(kCGEventLeftMouseDragged, p, kCGMouseButtonLeft, _clickState);
    } else if (phase == SLD_POINTER_UP) {
        PostMouse(kCGEventLeftMouseUp, p, kCGMouseButtonLeft, _clickState);
    } else if (phase == SLD_POINTER_RIGHT_CLICK) {
        PostMouse(kCGEventMouseMoved, p, kCGMouseButtonLeft, 0);
        PostMouse(kCGEventRightMouseDown, p, kCGMouseButtonRight, 1);
        PostMouse(kCGEventRightMouseUp, p, kCGMouseButtonRight, 1);
    }
}

- (void)scrollX:(int32_t)dx y:(int32_t)dy {
    if (!_display || !AXIsProcessTrusted()) return;
    dx = MAX(-2000, MIN(2000, dx)); dy = MAX(-2000, MIN(2000, dy));
    CGEventRef e = CGEventCreateScrollWheelEvent2(NULL, kCGScrollEventUnitPixel, 2, dy, dx, 0);
    if (!e) return;
    CGEventPost(kCGHIDEventTap, e); CFRelease(e);
}

@end

#pragma mark - Menu bar

@interface MenuTarget : NSObject
@end
@implementation MenuTarget
- (void)openScreenRecording { [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"]]; }
- (void)openAccessibility { [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]]; }
- (void)openDisplays { [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.Displays-Settings.extension"]]; }
- (void)setText:(NSMenuItem *)item {
    [NSUserDefaults.standardUserDefaults setObject:item.representedObject forKey:@"text"];
    for (NSMenuItem *other in item.menu.itemArray) other.state = other == item ? NSControlStateValueOn : NSControlStateValueOff;
    Log(@"Text size saved. On the iPhone tap Close, then open the second screen again to apply it.");
}
- (void)quit { [NSApp terminate:nil]; }
@end

static MenuTarget *gMenuTarget;

static void InstallMenuBarItem(void) {
    gMenuTarget = [MenuTarget new];
    gStatusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSImage *icon = [NSImage imageWithSystemSymbolName:@"iphone.gen3.landscape" accessibilityDescription:@"ScreenLink"] ?: [NSImage imageWithSystemSymbolName:@"iphone" accessibilityDescription:@"ScreenLink"];
    if (icon) gStatusItem.button.image = icon; else gStatusItem.button.title = @"ScreenLink";
    NSMenu *menu = [NSMenu new];
    [menu addItemWithTitle:@"ScreenLink Sender: iPhone as second screen" action:nil keyEquivalent:@""];
    gStatusLine = [menu addItemWithTitle:@"Starting…" action:nil keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *text = [menu addItemWithTitle:@"Text size on iPhone" action:nil keyEquivalent:@""];
    NSMenu *sizes = [NSMenu new]; NSString *current = [NSUserDefaults.standardUserDefaults stringForKey:@"text"] ?: @"medium";
    for (NSString *size in @[@"small", @"medium", @"large"]) {
        NSMenuItem *item = [sizes addItemWithTitle:size.capitalizedString action:@selector(setText:) keyEquivalent:@""];
        item.target = gMenuTarget; item.representedObject = size; item.state = [size isEqualToString:current] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    text.submenu = sizes;
    NSArray *links = @[@[@"Arrange displays…", @"openDisplays"], @[@"Allow screen recording…", @"openScreenRecording"], @[@"Allow touch control (Accessibility)…", @"openAccessibility"]];
    for (NSArray *link in links) [menu addItemWithTitle:link[0] action:NSSelectorFromString(link[1]) keyEquivalent:@""].target = gMenuTarget;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit ScreenLink Sender" action:@selector(quit) keyEquivalent:@"q"].target = gMenuTarget;
    gStatusItem.menu = menu;
}

#pragma mark - main

int main(int argc, const char **argv) {
    @autoreleasepool {
        SenderOptions options;
        if (!ParseOptions(argc, argv, &options)) { PrintUsage(); return 2; }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        InstallMenuBarItem();
        Sender *sender = [[Sender alloc] initWithOptions:options];
        [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationWillTerminateNotification object:nil queue:nil usingBlock:^(NSNotification *n) { (void)n; [sender shutdown]; }];
        [sender start];
        signal(SIGINT, SIG_IGN); signal(SIGTERM, SIG_IGN);
        NSMutableArray *sources = [NSMutableArray array];
        const int signals[] = {SIGINT, SIGTERM};
        for (size_t i = 0; i < 2; i++) {
            dispatch_source_t source = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, (uintptr_t)signals[i], 0, dispatch_get_main_queue());
            dispatch_source_set_event_handler(source, ^{ Log(@"Stopping; removing the virtual display."); [sender shutdown]; exit(0); });
            dispatch_resume(source); [sources addObject:source];
        }
        [NSApp run];
        (void)sources;
    }
    return 0;
}
