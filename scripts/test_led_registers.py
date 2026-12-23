#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Exercise the actual LP5521 driver routines against a faulting register bus."""
from pathlib import Path
import re
import subprocess
import tempfile

src = Path(__file__).resolve().parents[1] / "external/linux/drivers/leds"
common = (src / "leds-lp55xx-common.c").read_text()
chip = (src / "leds-lp5521.c").read_text()


def routine(source, name):
    return re.search(r"^\w[^\n]*?\b" + name + r"\(.*?^}", source, re.M | re.S)[0]


mock = r"""
#include <assert.h>
#include <stdbool.h>
#include <errno.h>
#include <string.h>
#include <sys/types.h>
typedef unsigned char u8;
enum lp55xx_engine_index { LP55XX_ENGINE_INVALID, LP55XX_ENGINE_1,
                           LP55XX_ENGINE_2, LP55XX_ENGINE_3 };
#define LP55XX_ENGINE_DISABLED 0
#define LP55XX_ENGINE_RUN 1
#define LP55XX_ENGINE_LOAD 2
#define guard(type) (void)
#define to_i2c_client(dev) (dev)
#define i2c_get_clientdata(dev) ((dev)->led)
struct device_attribute;
struct device { struct lp55xx_led *led; };
struct lp55xx_engine { int mode; };
struct lp55xx_chip;
#define LP55xx_MODE_ENGn_SHIFT(n, shift) ((shift) + (2 * (3 - (n))))
#define LP55xx_MODE_ENGn_MASK(n, shift) (3 << LP55xx_MODE_ENGn_SHIFT(n, shift))
#define LP55xx_EXEC_ENGn_MASK(n, shift) LP55xx_MODE_ENGn_MASK(n, shift)
#define LP55xx_MODE_LOAD_ENG 1
#define LP55xx_REG_PROG_PAGE_SEL 0x4f
#define LP55xx_PAGE_OFFSET(n, pages) (((n) - 1) * (pages))
struct lp55xx_reg { u8 addr, shift; };
struct lp55xx_led;
struct lp55xx_device_config {
    struct lp55xx_reg reg_op_mode, reg_exec, reg_led_current_base;
    u8 engine_stop_mode, pages_per_engine;
    unsigned int engine_hold_us;
    int (*set_led_current)(struct lp55xx_led *, u8);
    int (*run_engine)(struct lp55xx_chip *, bool);
};
struct lp55xx_chip {
    int lock;
    const struct lp55xx_device_config *cfg;
    enum lp55xx_engine_index engine_idx;
    struct lp55xx_engine engines[3];
};
struct lp55xx_led { struct lp55xx_chip *chip; u8 led_current, chan_nr; };
static int kstrtoul(const char *buf, int base, unsigned long *val) {
    assert(!strcmp(buf, "0"));
    *val = 0;
    return 0;
}
static u8 regs[8];
static bool fail_read, fail_write;
/* Successful writes and waits in order: address << 8 | value, or a wait. */
enum { WAIT_OPMODE = 0x10000, WAIT_EXEC };
static int events[16], nevents;
static int fail_after = -1; /* fail writes once this many have succeeded */
static void event(int what) {
    assert(nevents < 16);
    events[nevents++] = what;
}
static int lp55xx_read(struct lp55xx_chip *chip, u8 addr, u8 *val) {
    if (fail_read) return -EIO;
    *val = regs[addr];
    return 0;
}
static int lp55xx_write(struct lp55xx_chip *chip, u8 addr, u8 val) {
    if (fail_write || !fail_after) return -EREMOTEIO;
    if (fail_after > 0) fail_after--;
    regs[addr] = val;
    event(addr << 8 | val);
    return 0;
}
static void lp55xx_wait_opmode_done(struct lp55xx_chip *chip) { event(WAIT_OPMODE); }
static void usleep_range(unsigned long min, unsigned long max) {
    assert(min >= 488 && max >= min); /* only used for EXEC here */
    event(WAIT_EXEC);
}
#define EXPECT(...) do { \
    int want[] = { __VA_ARGS__ }; \
    assert(nevents == sizeof(want) / sizeof(*want)); \
    assert(!memcmp(events, want, sizeof(want))); \
} while (0)
static void lp5521_wait_enable_done(void) {}
static int lp55xx_run_engine_common(struct lp55xx_chip *chip) { return 0; }
"""
tests = r"""
int main(void) {
    struct lp55xx_device_config config = {
        .reg_op_mode = {1, 0}, .reg_exec = {0, 0}, .reg_led_current_base = {5, 0},
        .engine_stop_mode = 3, .engine_hold_us = 500,
        .set_led_current = lp55xx_set_led_current,
        .run_engine = lp5521_run_engine,
    };
    struct lp55xx_chip chip = {.cfg = &config, .engine_idx = LP55XX_ENGINE_1};
    struct lp55xx_led led = {.chip = &chip, .led_current = 20};
    struct device dev = {&led};
    regs[5] = 20;
    fail_write = true;
    assert(lp55xx_apply_current(&led, 50) == -EREMOTEIO);
    assert(led.led_current == 20 && regs[5] == 20);
    fail_write = false;
    assert(lp55xx_apply_current(&led, 50) == 0);
    assert(led.led_current == 50 && regs[5] == 50);

    regs[1] = 0x2b; /* engines 1 and 2 running, 3 direct */
    chip.engines[0].mode = 1;
    fail_read = true;
    assert(run_engine_store(&dev, NULL, "0", 1) == -EIO);
    assert(chip.engines[0].mode == 1 && regs[1] == 0x2b);
    fail_read = false;
    fail_write = true;
    assert(run_engine_store(&dev, NULL, "0", 1) == -EREMOTEIO);
    assert(chip.engines[0].mode == 1 && regs[1] == 0x2b);
    assert(lp55xx_store_engine_mode(&dev, NULL, "disabled", 8, 1) == -EREMOTEIO);
    assert(lp55xx_store_engine_mode(&dev, NULL, "load", 4, 1) == -EREMOTEIO);
    assert(chip.engines[0].mode == LP55XX_ENGINE_RUN && regs[1] == 0x2b);
    fail_write = false;
    assert(run_engine_store(&dev, NULL, "0", 1) == 1);
    assert(regs[1] == 0x3b && chip.engines[0].mode == LP55XX_ENGINE_DISABLED);
    regs[1] = 0x2b;
    chip.engines[0].mode = LP55XX_ENGINE_RUN;
    assert(lp55xx_store_engine_mode(&dev, NULL, "disabled", 8, 1) == 8);
    assert(chip.engines[0].mode == LP55XX_ENGINE_DISABLED);
    assert(regs[1] == 0x3b);

    /* TI SNVS441I 7.5.2.3: leave RUN through EXEC hold, then disabled. */
    regs[0] = 0xe8; /* engines 1 and 2 running */
    regs[1] = 0x2b;
    chip.engines[0].mode = LP55XX_ENGINE_RUN;
    nevents = 0;
    assert(run_engine_store(&dev, NULL, "0", 1) == 1);
    EXPECT(0x00c8, WAIT_EXEC, 0x010b, WAIT_OPMODE, 0x013b, WAIT_OPMODE);

    regs[0] = 0xe8;
    regs[1] = 0x2b;
    nevents = 0;
    assert(lp55xx_store_engine_mode(&dev, NULL, "disabled", 8, 1) == 8);
    EXPECT(0x00c8, WAIT_EXEC, 0x010b, WAIT_OPMODE, 0x013b, WAIT_OPMODE);

    /* Loading stops at disabled, without passing through direct mode. */
    regs[0] = 0xe8;
    regs[1] = 0x2b;
    nevents = 0;
    assert(lp55xx_store_engine_mode(&dev, NULL, "load", 4, 1) == 4);
    EXPECT(0x00c8, WAIT_EXEC, 0x010b, WAIT_OPMODE, 0x011b, WAIT_OPMODE);
    assert(chip.engines[0].mode == LP55XX_ENGINE_LOAD);

    /* Hold and disable succeed, entering load fails. */
    regs[0] = 0xe8;
    regs[1] = 0x2b;
    chip.engines[0].mode = LP55XX_ENGINE_RUN;
    nevents = 0;
    fail_after = 2;
    assert(lp55xx_store_engine_mode(&dev, NULL, "load", 4, 1) == -EREMOTEIO);
    assert(chip.engines[0].mode == LP55XX_ENGINE_DISABLED && regs[1] == 0x0b);
    fail_after = -1;

    /* Stopping with no engine selected succeeds and touches nothing. */
    chip.engine_idx = LP55XX_ENGINE_INVALID;
    nevents = 0;
    assert(run_engine_store(&dev, NULL, "0", 1) == 1);
    assert(!nevents);

    /* Chips without a hold time or stop mode only clear OP MODE. */
    chip.engine_idx = LP55XX_ENGINE_1;
    config.engine_stop_mode = 0;
    config.engine_hold_us = 0;
    regs[1] = 0x2b;
    nevents = 0;
    assert(lp55xx_store_engine_mode(&dev, NULL, "disabled", 8, 1) == 8);
    EXPECT(0x010b, WAIT_OPMODE);
}
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "test.c"
    path.write_text("\n".join([mock, routine(common, "lp55xx_update_bits"),
                               routine(common, "lp55xx_set_led_current"),
                               routine(common, "lp55xx_apply_current"),
                               routine(common, "lp55xx_load_engine"),
                               routine(common, "lp55xx_stop_engine"),
                               *([routine(common, "lp55xx_disable_engine")]
                                 if "lp55xx_disable_engine(" in common else []),
                               routine(chip, "lp5521_run_engine"),
                               routine(common, "run_engine_store"),
                               routine(common, "lp55xx_store_engine_mode"), tests]))
    exe = path.with_suffix("")
    subprocess.run(["cc", str(path), "-o", str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
print("LP5521 current, engine isolation, stop order and I2C error tests passed")
