/* Host test of bq2415x_set_autotimer() and bq2415x_timer_error(), see scripts/test_bq2415x_error.py */
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>

enum { BQ2415X_TIMER_RESET, BQ2415X_MODE_OFF, BQ2415X_MODE_BOOST };
#define BQ2415X_TIMER_TIMEOUT	10
#define HZ			100

struct mutex { bool held; };
struct work { bool queued; };
struct kobject { int x; };
struct charger { struct { struct kobject kobj; } dev; };
struct bq2415x_device { struct work work; struct charger *charger; void *dev; const char *timer_error; int autotimer, automode, mode; };

static int bad, system_freezable_wq;
static bool in_work;
static struct mutex bq2415x_timer_mutex;

#define CHECK(c, m) do { if (!(c)) { bad = 1; printf("FAIL line %d: %s\n", __LINE__, m); } } while (0)
#define dev_err(d, ...) ((void)(d))

static void mutex_lock(struct mutex *m) { CHECK(!m->held, "deadlock"); m->held = true; }
static void mutex_unlock(struct mutex *m) { m->held = false; }
static void sysfs_notify(struct kobject *k, void *d, const char *a) { (void)k; (void)d; (void)a; }
static int bq2415x_exec_command(struct bq2415x_device *b, int c) { (void)b; return c; }
static int bq2415x_set_mode(struct bq2415x_device *b, int m) { b->mode = m; return 0; }
static void queue_delayed_work(int wq, struct work *w, int t) { (void)wq; (void)t; w->queued = true; }

static void cancel_delayed_work_sync(struct work *w)
{
	CHECK(!in_work, "the work waits for itself");
	w->queued = false;
}

#include "bq2415x-extract.h"

int main(void)
{
	struct charger c = {};
	struct bq2415x_device bq = { .charger = &c, .automode = 1, .mode = BQ2415X_MODE_BOOST };

	bq2415x_set_autotimer(&bq, 1);
	CHECK(bq.autotimer && bq.work.queued, "not started");

	bq.work.queued = false;		/* it runs now */
	in_work = true;
	bq2415x_timer_error(&bq, "Battery overvoltage protection");
	in_work = false;
	CHECK(!bq.autotimer && !bq.automode && !bq.work.queued, "still polls after a fault");
	CHECK(bq.mode == BQ2415X_MODE_OFF && bq.timer_error, "the charger is not off");

	bq2415x_set_autotimer(&bq, 1);	/* user space may start it again */
	CHECK(bq.autotimer && bq.work.queued && !bq.timer_error, "cannot be started again");
	bq2415x_set_autotimer(&bq, 0);
	CHECK(!bq.autotimer && !bq.work.queued, "not stopped");
	if (!bad)
		puts("bq2415x error: ok");
	return bad;
}
