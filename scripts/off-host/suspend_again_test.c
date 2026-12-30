/* Host test of the kernel's suspend-again-3xxx.h, see scripts/test_suspend_again.py: the loop of the PM core with events at each point */
#include <stdbool.h>
#include <stdio.h>

#include "suspend-again-3xxx.h"

static int bad;
static struct omap3_suspend_again s;
static struct omap3_wake_events now;
static bool hard;	/* pm_wakeup_pending(): an armed interrupt came */

/* Where in a round the wake-up comes. ARMED: the interrupts wake the system by themselves */
enum { SLEEP, WITH_TIMER, IRQS_ON, NOIRQ, EARLY, AGAIN, LATE, SUSPEND_NOIRQ, ARMED, NONE };
static const char * const where[] = { "in the sleep", "with the timer", "irqs on", "noirq resume", "early resume",
				      "after suspend_again", "late suspend", "before the irqs are armed", "armed", "never" };
/*
 * What it is: an interrupt with its event, one whose driver reports nothing, an event that is still active, one without an interrupt, and an
 * interrupt that its driver has disabled for the suspend (all of the TWL's): it is only masked, not counted, and cannot wake the SoC any more
 */
enum { IRQ_EVENT, IRQ_ONLY, ACTIVE, EVENT_ONLY, IRQ_DISABLED, KINDS };

static void wake(int kind)
{
	if (kind == IRQ_DISABLED) {
		now.missed = 23;
		return;
	}
	if (kind != EVENT_ONLY)
		now.irqs++;
	if (kind == ACTIVE)
		now.active = true;
	else if (kind != IRQ_ONLY)
		now.wakeups++;
}

/* Returns the number of sleeps; at most 5 */
static int run(int limit, int round, int at, int kind)
{
	int n = 0;

	s = (struct omap3_suspend_again){ .limit = limit };
	hard = false;
	for (;;) {
		bool here = n == round;
		bool fired;

		if (here && at == LATE)
			wake(kind);
		if (here && at == SUSPEND_NOIRQ)
			wake(kind);
		if (here && at == ARMED)
			hard = true;
		if (hard)
			return n;		/* suspend_enter() does not call enter() */
		if (omap3_suspend_woken(&s, now))
			return n;
		here = ++n == round;
		fired = limit && !(here && at == SLEEP);
		if (here && (at == SLEEP || at == WITH_TIMER))
			hard = true;		/* as soon as interrupts are on */
		omap3_suspend_slept(&s, fired, now);
		if (here && at >= IRQS_ON && at <= EARLY)
			wake(kind);
		if (!s.again || hard || n == 5)
			return n;
		if (here && at == AGAIN)
			wake(kind);
	}
}

static void expect(int got, int want, int round, int at, int kind)
{
	if (got != want) {
		bad = 1;
		printf("FAIL: round %d, %s, kind %d: %d sleeps, not %d\n", round, where[at], kind, got, want);
	}
}

int main(void)
{
	int round, at, kind;

	expect(run(0, 1, NONE, 0), 1, 0, NONE, 0);	/* no limit: one sleep as before */
	expect(run(0, 1, SLEEP, 0), 1, 1, SLEEP, 0);
	expect(run(25, 9, NONE, 0), 5, 9, NONE, 0);	/* nothing comes: sleeps on */

	for (round = 1; round < 4; round++)
		for (at = SLEEP; at < NONE; at++)
			for (kind = 0; kind < KINDS; kind++) {
				now = (struct omap3_wake_events){ .irqs = 7, .wakeups = 3 };
				expect(run(25, round, at, kind), round, round, at, kind);
			}

	/* Also before the first sleep, with and without a limit */
	for (at = LATE; at <= SUSPEND_NOIRQ; at++)
		for (round = 0; round <= 25; round += 25) {
			now = (struct omap3_wake_events){ .irqs = 7 };
			expect(run(round, 0, at, IRQ_DISABLED), 0, 0, at, IRQ_DISABLED);
		}

	/* An event that was already active before is no reason to wake up, and its end is one */
	now = (struct omap3_wake_events){ .irqs = 7, .wakeups = 3, .active = true };
	expect(run(25, 9, NONE, 0), 5, 9, NONE, 0);

	/* A wake-up that ended one suspend does not end the next */
	now = (struct omap3_wake_events){ .irqs = 0xffffffff, .wakeups = 3 };
	run(25, 2, NOIRQ, IRQ_EVENT);
	expect(run(25, 9, NONE, 0), 5, 9, NONE, 0);

	if (!bad)
		puts("suspend again: ok");
	return bad;
}
