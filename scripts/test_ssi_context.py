#!/usr/bin/env python3
"""ssi_restore_port_ctx() of the patched kernel with simulated registers: python3 -I scripts/test_ssi_context.py [SOURCE]
CORE OFF resets the port, and MPU_STATUS then claims data on every channel (0x03efbfff, measured by the rm696 port).
Restoring MPU_ENABLE must not turn that into interrupts, but without a loss a real status must stay."""
import pathlib
import re
import subprocess
import sys
import tempfile

TOP = pathlib.Path(__file__).resolve().parent.parent
SOURCE = TOP / "external/linux/drivers/hsi/controllers/omap_ssi_port.c"

HARNESS = r"""
#include <stdint.h>
#include <stdio.h>
typedef uint32_t u32;
#define __iomem
struct device { void *parent; };
struct hsi_port { struct device device; int num; };
struct hsi_controller { void *drv; };
struct omap_ssi_controller { char *sys; };
struct omap_ssi_port { struct hsi_port *dev; char *sst_base, *ssr_base; u32 sys_mpu_enable;
	struct { u32 frame_size, channels, arb_mode, timeout; } sst, ssr; };
#define to_hsi_port(d) (d)
#define to_hsi_controller(p) ((struct hsi_controller *)(p))
#define hsi_controller_drvdata(c) ((struct omap_ssi_controller *)(c)->drv)
#define SSI_MPU_STATUS_REG(p, i) 0
#define SSI_MPU_ENABLE_REG(p, i) 4
enum { SSI_SST_FRAMESIZE_REG = 0, SSI_SST_CHANNELS_REG = 4, SSI_SST_ARBMODE_REG = 8 };
enum { SSI_SSR_FRAMESIZE_REG = 0, SSI_SSR_CHANNELS_REG = 4, SSI_SSR_TIMEOUT_REG = 8 };
static u32 sys[2], sst[3], ssr[3], fired;
static u32 readl(const void *a) { return *(const u32 *)a; }
static void writel(u32 v, void *a)
{
	if (a == (void *)&sys[0])
		sys[0] &= ~v;		/* write 1 to clear */
	else
		*(u32 *)a = v;
	fired |= sys[0] & sys[1];
}
#define readl_relaxed readl
#define writel_relaxed writel

@FUNCTION@
static int bad;
static void run(const char *what, u32 saved, u32 enable, u32 status, u32 want_status, u32 want_fired)
{
	struct omap_ssi_controller c = { (char *)sys };
	struct hsi_controller ssi = { &c };
	struct hsi_port port = { { &ssi }, 0 };
	struct omap_ssi_port p = { &port, (char *)sst, (char *)ssr, saved, { 31, 4, 1, 0 }, { 31, 4, 0, 9 } };

	sys[0] = status;
	sys[1] = enable;
	fired = 0;
	ssi_restore_port_ctx(&p);
	if (sys[0] != want_status || fired != want_fired || sys[1] != saved || sst[1] != 4 || ssr[2] != 9) {
		printf("FAIL: %s: status %08x interrupts %08x enable %08x\n", what, sys[0], fired, sys[1]);
		bad = 1;
	}
}

int main(void)
{
	run("context lost", 0x100, 0, 0x03efbfff, 0xff, 0);
	run("context lost, write pending", 0x101, 0, 0x03efbfff, 0xff, 1);
	run("context kept, a real word waits", 0x100, 0x100, 0x100, 0x100, 0x100);
	run("nothing enabled", 0, 0, 0x100, 0x100, 0);
	puts(bad ? "FAILED" : "ok");
	return bad;
}
"""


def main(source):
    text = pathlib.Path(source).read_text()
    function = re.search(r"^static int ssi_restore_port_ctx\(.*?^}\n", text, re.M | re.S).group()
    with tempfile.TemporaryDirectory() as tmp:
        c = pathlib.Path(tmp) / "test.c"
        binary = pathlib.Path(tmp) / "test"
        c.write_text(HARNESS.replace("@FUNCTION@", function))
        subprocess.run(["cc", "-std=gnu11", "-Wall", "-fsanitize=address,undefined", "-o", binary, c], check=True)
        return subprocess.run([binary]).returncode


sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else SOURCE))
