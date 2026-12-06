# ScreenLink 0.10 — iPhone as Mac second screen

## What was added

- `mac/ScreenLinkSender.m`: a Mac command-line sender. When the iPhone connects, it sends the size of its screen area. The sender then creates a matching HiDPI virtual display (private `CGVirtualDisplay` API), captures it with ScreenCaptureKit, encodes low-latency H.264 (no B-frames) with VideoToolbox, and streams it over TCP port 7979. It is advertised over Bonjour as `_screenlinkdsp._tcp`.
- `App/SecondScreen.m`: a full-screen iPhone mode. It browses for the sender, decodes with `AVSampleBufferDisplayLayer`, and sends touches back as mouse events (posted on the Mac with `CGEventPost`).
- `App/SLDisplayProtocol.h`: the shared wire format, with a portable test (`tools/test_display_protocol.c`).
- Slow-network handling: when more than 3 MB is waiting to be sent, the sender skips frames until the next keyframe instead of building up delay. A decoder failure on the phone requests a fresh keyframe.

## Test sequence

1. On the Mac: `bash mac/run_sender.command`. Grant Screen Recording and Accessibility to Terminal, then restart it.
2. On the iPhone: install 0.10, put it on the same Wi-Fi as the Mac, then tap **Use as Mac second screen**. Allow Local Network.
3. Expected log on the Mac: `iPhone connected` → `Second screen ready` → `H.264 encoder ready` → `Streaming …`.
4. Drag a window onto the new display. Check: motion is smooth, a tap clicks, a drag moves a window, two-finger scrolling works, and holding opens a context menu.
5. Rotate the phone. The display should change shape within about a second.
6. Close the second screen on the phone. After 10 seconds the display disappears and its windows move back to the Mac.

If it fails, copy the sender's Terminal output and the phone log (**Copy test log**).

## Validation

The protocol test checks header bounds, CONFIG round trip and malformed lengths, AVCC NAL validation and coordinate normalisation. CI compiles the Mac sender and the iOS app. Neither the compile nor these tests prove it works on a real Mac and iPhone; that still needs the device test above.
