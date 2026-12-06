// Wire protocol between the Mac sender (mac/ScreenLinkSender.m) and the
// iPhone "Mac second screen" mode (App/SecondScreen.m). Plain C, shared by both.
//
// Every message: u32 payload length (big-endian, header excluded) | u8 type | payload.
//
// Mac -> iPhone
//   SLD_MSG_CONFIG   u16 spsLen | sps | u16 ppsLen | pps      (sent before every keyframe)
//   SLD_MSG_FRAME    u8 flags (bit0 = keyframe) | H.264 AVCC data (4-byte NAL lengths)
// iPhone -> Mac
//   SLD_MSG_HELLO    u32 widthPixels | u32 heightPixels        (area the phone shows video in)
//   SLD_MSG_POINTER  u8 phase | u16 x | u16 y                  (x, y normalised 0..65535)
//   SLD_MSG_SCROLL   i32 dx | i32 dy                           (Mac points, finger direction)
//   SLD_MSG_KEYFRAME (empty)                                   (decoder needs a fresh keyframe)
#ifndef SL_DISPLAY_PROTOCOL_H
#define SL_DISPLAY_PROTOCOL_H
#include <stdint.h>
#include <stddef.h>

#define SLD_SERVICE "_screenlinkdsp._tcp"
#define SLD_PORT_STRING "7979"

enum { SLD_HEADER_SIZE = 5, SLD_MAX_PAYLOAD = 8 * 1024 * 1024, SLD_MAX_CONTROL_PAYLOAD = 64 };
enum { SLD_MSG_CONFIG = 1, SLD_MSG_FRAME = 2, SLD_MSG_HELLO = 10, SLD_MSG_POINTER = 11, SLD_MSG_SCROLL = 12, SLD_MSG_KEYFRAME = 13 };
enum { SLD_POINTER_DOWN = 0, SLD_POINTER_MOVE = 1, SLD_POINTER_UP = 2, SLD_POINTER_RIGHT_CLICK = 3 };
enum { SLD_FRAME_KEY = 1 };

static inline void sld_put16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v >> 8); p[1] = (uint8_t)v; }
static inline void sld_put32(uint8_t *p, uint32_t v) { p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16); p[2] = (uint8_t)(v >> 8); p[3] = (uint8_t)v; }
static inline uint16_t sld_get16(const uint8_t *p) { return (uint16_t)((p[0] << 8) | p[1]); }
static inline uint32_t sld_get32(const uint8_t *p) { return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3]; }

static inline void sld_write_header(uint8_t out[SLD_HEADER_SIZE], uint8_t type, uint32_t payloadLength) {
    sld_put32(out, payloadLength); out[4] = type;
}
/// Returns 0 when the header is acceptable for a receiver allowing at most maxPayload bytes.
static inline int sld_read_header(const uint8_t in[SLD_HEADER_SIZE], uint32_t maxPayload, uint8_t *type, uint32_t *payloadLength) {
    uint32_t length = sld_get32(in);
    if (length > maxPayload) return -1;
    *type = in[4]; *payloadLength = length; return 0;
}

/// Writes a CONFIG payload into out (capacity outSize). Returns bytes written or 0 if it does not fit.
static inline size_t sld_write_config(uint8_t *out, size_t outSize, const uint8_t *sps, uint16_t spsLen, const uint8_t *pps, uint16_t ppsLen) {
    size_t need = 4u + spsLen + ppsLen;
    if (need > outSize || spsLen == 0 || ppsLen == 0) return 0;
    sld_put16(out, spsLen); for (uint16_t i = 0; i < spsLen; i++) out[2 + i] = sps[i];
    sld_put16(out + 2 + spsLen, ppsLen); for (uint16_t i = 0; i < ppsLen; i++) out[4 + spsLen + i] = pps[i];
    return need;
}
/// Returns 0 and points sps/pps into payload when the CONFIG payload is well formed.
static inline int sld_read_config(const uint8_t *p, size_t n, const uint8_t **sps, uint16_t *spsLen, const uint8_t **pps, uint16_t *ppsLen) {
    if (n < 2) return -1;
    uint16_t a = sld_get16(p);
    if (a == 0 || n < 4u + a) return -1;
    uint16_t b = sld_get16(p + 2 + a);
    if (b == 0 || n != 4u + a + b) return -1;
    *sps = p + 2; *spsLen = a; *pps = p + 4 + a; *ppsLen = b; return 0;
}
/// Returns 1 when data is a non-empty run of 4-byte-length-prefixed NAL units that exactly fills n bytes.
static inline int sld_avcc_valid(const uint8_t *p, size_t n) {
    size_t at = 0;
    if (n == 0) return 0;
    while (at < n) {
        if (n - at < 4) return 0;
        uint32_t len = sld_get32(p + at); at += 4;
        if (len == 0 || len > n - at) return 0;
        at += len;
    }
    return 1;
}
static inline uint16_t sld_normalise(double v) {
    if (!(v > 0)) return 0;          // also catches NaN
    if (v >= 1) return 65535;
    return (uint16_t)(v * 65535.0 + 0.5);
}
#endif
