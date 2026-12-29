"""ssi_pio_complete() of the patched kernel with a simulated port: python3 -I scripts/test_ssi_pio.py [SOURCE]
A flush can empty the queues between the interrupt thread's look at the status and this function
taking the lock. It must then leave everything alone: v48 crashed the phone by using the list head
of an empty queue as a message."""
import pathlib
import re
import subprocess
import sys
import tempfile

TOP = pathlib.Path(__file__).resolve().parent.parent
SOURCE = TOP / "external/linux/drivers/hsi/controllers/omap_ssi_port.c"

HARNESS = r"""
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
typedef uint32_t u32;
#define __iomem
#define dev_dbg(...) do { } while (0)
struct list_head { struct list_head *next, *prev; };
#define list_first_entry(h, t, m) ((t *)((char *)(h)->next - offsetof(t, m)))
static int list_empty(struct list_head *h) { return h->next == h; }
static void list_init(struct list_head *h) { h->next = h->prev = h; }
static void list_del(struct list_head *e) { e->prev->next = e->next; e->next->prev = e->prev; }
enum { HSI_MSG_READ, HSI_MSG_WRITE };
enum { HSI_STATUS_COMPLETED, HSI_STATUS_PENDING, HSI_STATUS_PROCEEDING };
struct scatterlist { void *buf; unsigned int length; };
#define sg_virt(s) ((s)->buf)
struct hsi_msg { struct list_head link; struct { struct scatterlist *sgl; unsigned int nents; } sgt;
	void (*complete)(struct hsi_msg *); int status; unsigned int actual_len, channel; int ttype; };
struct device { void *parent; };
struct hsi_port { struct device device; int num; void *drv; };
struct hsi_controller { void *drv; };
struct omap_ssi_controller { char *sys; };
struct omap_ssi_port { int lock; void *pdev; char *sst_base, *ssr_base; struct list_head txqueue[4], rxqueue[4]; };
#define to_hsi_controller(p) ((struct hsi_controller *)(p))
#define hsi_controller_drvdata(c) ((struct omap_ssi_controller *)(c)->drv)
#define hsi_port_drvdata(p) ((struct omap_ssi_port *)(p)->drv)
#define SSI_DATAACCEPT(ch) (1u << (ch))
#define SSI_DATAAVAILABLE(ch) (1u << ((ch) + 8))
#define SSI_MPU_STATUS_REG(p, i) 0
#define SSI_MPU_ENABLE_REG(p, i) 4
#define SSI_SST_BUFFER_CH_REG(ch) (16 + 4 * (ch))
#define SSI_SSR_BUFFER_CH_REG(ch) (16 + 4 * (ch))
static u32 sys[2], sst[16], ssr[16];
static int locked, puts_, completed, transfers;
static void *status_at = &sys[0];
static u32 readl(const void *a) { return *(const u32 *)a; }
static void writel(u32 v, void *a) { if (a == status_at) sys[0] &= ~v; else *(u32 *)a = v; }
#define writel_relaxed writel
static void spin_lock_bh(int *l) { locked++; *l = 1; }
static void spin_unlock_bh(int *l) { locked--; *l = 0; }
static void pm_runtime_put_autosuspend(void *p) { (void)p; puts_++; }
static int ssi_transfer(struct omap_ssi_port *p, struct list_head *q) { (void)p; (void)q; transfers++; return 0; }
static void done(struct hsi_msg *m) { (void)m; completed++; }

@FUNCTION@

static struct omap_ssi_controller octl = { (char *)sys };
static struct hsi_controller ctl = { &octl };
static struct omap_ssi_port op = { .sst_base = (char *)sst, .ssr_base = (char *)ssr };
static struct hsi_port port = { { &ctl }, 0, &op };
static u32 word; static struct scatterlist sg; static struct hsi_msg msg;
static void setup(int ttype, int status, struct list_head *q)
{
	memset(sst, 0, sizeof(sst)); memset(ssr, 0, sizeof(ssr));
	locked = puts_ = completed = transfers = 0;
	word = 0xabcd; sg = (struct scatterlist){ &word, 4 };
	msg = (struct hsi_msg){ .sgt = { &sg, 1 }, .complete = done, .status = status, .channel = 1, .ttype = ttype };
	msg.link.next = msg.link.prev = q; q->next = q->prev = &msg.link;
	sys[0] = sys[1] = ttype == HSI_MSG_WRITE ? SSI_DATAACCEPT(1) : SSI_DATAAVAILABLE(1);
}
#define CHECK(c) do { if (!(c)) { fprintf(stderr, "%s: %s\n", name, #c); return 1; } } while (0)
int main(int argc, char **argv)
{
	const char *name = argv[argc - 1];
	struct list_head *tx = &op.txqueue[1], *rx = &op.rxqueue[1];
	if (!strcmp(name, "write")) {
		setup(HSI_MSG_WRITE, HSI_STATUS_PROCEEDING, tx);
		ssi_pio_complete(&port, tx);
		CHECK(sst[5] == 0xabcd && !completed && !locked);
		sys[0] = SSI_DATAACCEPT(1);
		ssi_pio_complete(&port, tx);
		CHECK(completed == 1 && puts_ == 1 && transfers == 1 && !sys[1] && list_empty(tx) && !locked);
	} else if (!strcmp(name, "read")) {
		setup(HSI_MSG_READ, HSI_STATUS_PROCEEDING, rx);
		ssr[5] = 0x1234;
		ssi_pio_complete(&port, rx);
		CHECK(word == 0x1234 && completed == 1 && !puts_ && !sys[1] && list_empty(rx) && !locked);
	} else if (!strcmp(name, "flushed")) {	/* the queue is gone, so are the interrupts */
		setup(HSI_MSG_WRITE, HSI_STATUS_PROCEEDING, tx);
		list_init(tx); sys[0] = sys[1] = 0;
		ssi_pio_complete(&port, tx);
		CHECK(!completed && !puts_ && !transfers && !locked);
	} else {	/* flushed, and the client has queued a new message since */
		int w = !strcmp(name, "flushed-new-write");
		setup(w ? HSI_MSG_WRITE : HSI_MSG_READ, HSI_STATUS_PROCEEDING, w ? tx : rx);
		sys[0] = 0;
		ssi_pio_complete(&port, w ? tx : rx);
		CHECK(!completed && !puts_ && !msg.actual_len && !sst[5] && word == 0xabcd && sys[1] && !locked);
	}
	return 0;
}
"""


def main(source):
    text = pathlib.Path(source).read_text()
    function = re.search(r"^static void ssi_pio_complete\(.*?^}\n", text, re.M | re.S).group()
    bad = 0
    with tempfile.TemporaryDirectory() as tmp:
        c, binary = pathlib.Path(tmp, "t.c"), pathlib.Path(tmp, "t")
        c.write_text(HARNESS.replace("@FUNCTION@", function))
        subprocess.run(["cc", "-std=gnu11", "-g", "-Wall", "-fsanitize=address,undefined", "-o", binary, c], check=True)
        for name in ("write", "read", "flushed", "flushed-new-write", "flushed-new-read"):
            run = subprocess.run([binary, name], stderr=subprocess.PIPE, text=True)
            print("ok  " if not run.returncode else "FAIL", name)
            if run.returncode:
                bad = 1
                print("    ", next((x for x in run.stderr.splitlines() if x.strip(" =")), ""))
    return bad


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else SOURCE))
