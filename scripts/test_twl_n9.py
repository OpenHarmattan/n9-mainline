#!/usr/bin/env python3
"""The N9's TWL5031 scripts and sleep states in twl4030-power.c, as bytes, against those of Nokia's kernel. No phone.
Run: python3 -I scripts/test_twl_n9.py
NOKIA is what the same C program prints for Nokia's own file (arch/arm/mach-omap2/nokia-twl4030.c in
github.com/harmattan/kernel-plus-harmattan, branch harmattan-2632): python3 -I scripts/test_twl_n9.py THAT_FILE prints it."""
import pathlib, re, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent / "external/linux"
NOKIA = """\
warm reset: 01b0/2 1f0f/1 007f/2 010f/7 00ff/7 1e8f/1 01be/2
wakeup P1+P2: 1e7e/2
wakeup P3: 017e/55 1e7e/2
sleep: 1e78/2
resource 1: group ff type 0 type2 0 off 0 sleep 9
resource 2: group ff type 0 type2 0 off 0 sleep 9
resource 3: group ff type 0 type2 0 off 0 sleep 9
resource 4: group ff type 0 type2 0 off 0 sleep 9
resource 5: group ff type 0 type2 0 off 0 sleep 9
resource 6: group ff type 0 type2 0 off 0 sleep 9
resource 7: group 01 type 3 type2 0 off 0 sleep 0
resource 8: group ff type 0 type2 0 off 0 sleep 9
resource 10: group ff type 0 type2 0 off 0 sleep 9
resource 11: group 03 type 1 type2 2 off 0 sleep 8
resource 12: group 03 type 0 type2 2 off 0 sleep 8
resource 13: group 03 type 1 type2 2 off 0 sleep 8
resource 14: group 03 type 2 type2 2 off 0 sleep 8
resource 15: group 01 type 4 type2 0 off 0 sleep 0
resource 16: group 01 type 3 type2 0 off 0 sleep 0
resource 17: group ff type 0 type2 0 off 0 sleep 9
resource 18: group ff type 0 type2 0 off 0 sleep 9
resource 19: group ff type 0 type2 0 off 0 sleep 9
resource 21: group 07 type 2 type2 0 off 0 sleep 9
resource 22: group 05 type 0 type2 1 off 0 sleep 8
resource 23: group 05 type 3 type2 2 off 0 sleep 8
resource 25: group 04 type 0 type2 1 off 0 sleep 8
"""
MAIN = r"""
int main(void)
{
    const char *names[] = { "warm reset", "wakeup P1+P2", "wakeup P3", "sleep" };
    int flags[] = { TWL4030_WRST_SCRIPT, TWL4030_WAKEUP12_SCRIPT, TWL4030_WAKEUP3_SCRIPT, TWL4030_SLEEP_SCRIPT };
    for (int f = 0; f < 4; f++)
        for (int i = 0; i < DATA.num; i++)
            if (DATA.scripts[i]->flags == flags[f]) {
                printf("%s:", names[f]);
                for (int j = 0; j < DATA.scripts[i]->size; j++)
                    printf(" %04x/%d", DATA.scripts[i]->script[j].pmb_message, DATA.scripts[i]->script[j].delay);
                printf("\n");
            }
    for (int r = 1; r <= 28; r++)
        for (struct twl4030_resconfig *c = CONFIG; c->resource; c++)
            if (c->resource == r)
                printf("resource %d: group %02x type %d type2 %d off %d sleep %d\n", r, c->devgroup, c->type, c->type2,
                       c->remap_off, c->remap_sleep);
}
"""


def build(tables, data, config):
    twl = (ROOT / "include/linux/mfd/twl.h").read_text()
    defs = "\n".join(re.findall(r"^#define\s+(?:DEV_GRP_|RES_|MSG_|TWL4030_\w+_SCRIPT|TWL4030_RESCONFIG_UNDEF)(?:.*\\\n)*.*$", twl, re.M))
    structs = "\n".join(re.search(rf"^struct {n} \{{.*?^\}};", twl, re.M | re.S).group()
                        for n in ("twl4030_ins", "twl4030_script", "twl4030_resconfig", "twl4030_power_data"))
    head = "#include <stdio.h>\n#include <stdbool.h>\ntypedef unsigned char u8; typedef unsigned short u16;\n#define __initdata\n#define __init\n" \
           "#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))\n"
    with tempfile.TemporaryDirectory() as tmp:
        src = pathlib.Path(tmp, "t.c")
        src.write_text(head + defs + "\n" + structs + "\n" + tables + f"\n#define DATA {data}\n#define CONFIG {config}\n" + MAIN)
        subprocess.run(["gcc", "-Wall", "-Wno-sign-compare", "-Wno-unused", "-Werror", "-o", tmp + "/t", src], check=True)
        return subprocess.run([tmp + "/t"], check=True, capture_output=True, text=True).stdout


def ours():
    c = (ROOT / "drivers/mfd/twl4030-power.c").read_text()
    macros = c[c.index("/*\n * Usable values for .remap_sleep"):c.index("static int twl4030_write_script_byte")]
    idle = c[c.index("/* Broadcast message to put res to sleep */"):c.index("static struct twl4030_script *omap3_idle_scripts[]")]
    n9 = c[c.index("static struct twl4030_ins n9_wrst_seq[]"):c.index("static const struct of_device_id twl4030_power_of_match")]
    return build(macros + idle + n9, "n9_power", "n9_power.resource_config")


if len(sys.argv) > 1:
    n = pathlib.Path(sys.argv[1]).read_text()
    n = n[n.index("/*\n * Sequence to control"):n.index("void __init twl4030_get_nokia_powerdata")]
    print(build(n, "twl4030_nokia_script", "twl4030_rconfig"), end="")
    sys.exit()
got = ours()
for g, w in zip(got.splitlines() + [""] * 40, NOKIA.splitlines()):
    if g != w:
        print(f"FAILED: got  {g}\n        want {w}")
if got != NOKIA:
    sys.exit(1)
dts = (ROOT / "arch/arm/boot/dts/ti/omap/omap3-n9.dts").read_text()
prm = (ROOT / "arch/arm/mach-omap2/prm3xxx.c").read_text()
if '"nokia,twl5031-power-n9"' in dts and not re.search(r'"nokia,omap3-n9"\)\)\s*omap3xxx_prm_reset_bit = OMAP_RST_GS_MASK', prm):
    sys.exit("FAILED: the scripts are loaded, but the N9 does not reboot with the global software reset: it would stay dead")
# Nokia's twl4030_power_init() activates everything first: after a warm reset VDD1 and others stay in state "warm reset"
drv = (ROOT / "drivers/mfd/twl4030-power.c").read_text()
probe = drv[drv.index("static int twl4030_power_probe("):]
if "MSG_BROADCAST(TWL_DEV_GRP_P123, RES_GRP_ALL, RES_TYPE_ALL,\n\t\t\t\tRES_TYPE2_R0, RES_STATE_ACTIVE)" not in drv or \
        not re.search(r"\.activate_all\s*= true", drv[drv.index("static struct twl4030_power_data n9_power"):]) or \
        not 0 < probe.find("twl4030_activate_all()") < probe.find("twl4030_power_configure_scripts(pdata)"):
    sys.exit("FAILED: the N9 does not activate all resources before the scripts are loaded, as Nokia's kernel does")
if not re.search(r'if \(!of_machine_is_compatible\("nokia,omap3-n9"\)\)\s*twlreg_write\(info, TWL_MODULE_PM_RECEIVER, VREG_REMAP',
                 (ROOT / "drivers/regulator/twl-regulator.c").read_text()):
    sys.exit("FAILED: twl-regulator.c overwrites the N9's sleep states")
order = re.search(r"n9_scripts\[\] = \{(.*?)\};", drv, re.S).group(1)
if not order.index("wakeup_p12") < order.index("sleep_on"):
    sys.exit("FAILED: this driver wants the wake-up script loaded before the sleep script")
print(f"ok: {len(got.splitlines())} lines as in Nokia's kernel, reboot by the global software reset")
