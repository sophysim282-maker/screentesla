#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "../App/SLDisplayProtocol.h"

int main(void) {
    uint8_t h[SLD_HEADER_SIZE]; uint8_t type = 0; uint32_t len = 0;
    sld_write_header(h, SLD_MSG_FRAME, 123456);
    assert(sld_read_header(h, SLD_MAX_PAYLOAD, &type, &len) == 0 && type == SLD_MSG_FRAME && len == 123456);
    assert(sld_read_header(h, SLD_MAX_CONTROL_PAYLOAD, &type, &len) == -1);
    sld_write_header(h, SLD_MSG_KEYFRAME, 0);
    assert(sld_read_header(h, SLD_MAX_CONTROL_PAYLOAD, &type, &len) == 0 && type == SLD_MSG_KEYFRAME && len == 0);

    const uint8_t sps[] = {0x67, 0x64, 0x00, 0x1f, 0xac}; const uint8_t pps[] = {0x68, 0xee, 0x3c};
    uint8_t cfg[64]; size_t n = sld_write_config(cfg, sizeof cfg, sps, sizeof sps, pps, sizeof pps);
    assert(n == 4 + sizeof sps + sizeof pps);
    const uint8_t *s, *p; uint16_t sl, pl;
    assert(sld_read_config(cfg, n, &s, &sl, &p, &pl) == 0 && sl == sizeof sps && pl == sizeof pps);
    assert(memcmp(s, sps, sl) == 0 && memcmp(p, pps, pl) == 0);
    assert(sld_read_config(cfg, n - 1, &s, &sl, &p, &pl) == -1);
    assert(sld_read_config(cfg, n + 1, &s, &sl, &p, &pl) == -1);
    assert(sld_write_config(cfg, 5, sps, sizeof sps, pps, sizeof pps) == 0);

    const uint8_t good[] = {0, 0, 0, 2, 0x65, 0x88, 0, 0, 0, 1, 0x41};
    assert(sld_avcc_valid(good, sizeof good));
    assert(!sld_avcc_valid(good, sizeof good - 1));
    assert(!sld_avcc_valid(good, 3));
    const uint8_t zero[] = {0, 0, 0, 0};
    assert(!sld_avcc_valid(zero, sizeof zero));
    assert(!sld_avcc_valid(good, 0));

    assert(sld_normalise(-1) == 0 && sld_normalise(0) == 0 && sld_normalise(2) == 65535 && sld_normalise(0.5) == 32768);
    assert(sld_normalise(0.0 / 0.0) == 0);
    puts("display protocol tests passed");
    return 0;
}
