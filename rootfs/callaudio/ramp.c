/* The modem's own test of the speech link, no call or SIM needed: it sends back frames that hold
 * a counting pattern. */
#include <errno.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <cmtspeech.h>
#include "ramp.h"

#define RAMP_WORDS 81	/* 32 bits each: 324 bytes, about the size of a speech frame at 8 kHz */
#define PERIOD_MS 20	/* as in a call; requests back to back reset the modem */
#define ANSWER_MS 1000	/* the modem needs 1-2 ms */

static long now_ms(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1000L + t.tv_nsec / 1000000;
}

static void sleep_until(long ms)
{
	struct timespec t = { ms / 1000, ms % 1000 * 1000000L };

	while (clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &t, NULL) == EINTR)
		;
}

/* 1: intact, 0: damaged, -1: no frame, or a modem reset */
static int one_frame(cmtspeech_t *link, uint8_t start)
{
	long left, end = now_ms() + ANSWER_MS;

	if (cmtspeech_test_data_ramp_req(link, start, RAMP_WORDS))
		return -1;
	while ((left = end - now_ms()) > 0) {
		struct pollfd p = { .fd = cmtspeech_descriptor(link), .events = POLLIN };
		cmtspeech_buffer_t *buf;
		int flags = 0, good;

		if (poll(&p, 1, left) <= 0 || cmtspeech_check_pending(link, &flags) <= 0)
			continue;
		if (flags & CMTSPEECH_EVENT_CONTROL) {
			cmtspeech_event_t e;

			if (!cmtspeech_read_event(link, &e) && e.msg_type == CMTSPEECH_EVENT_RESET)
				return -1;
		}
		if (!(flags & CMTSPEECH_EVENT_DL_DATA) || cmtspeech_dl_buffer_acquire(link, &buf))
			continue;
		good = buf->pcount == RAMP_WORDS * 4;
		for (int i = 0; good && i < buf->pcount; i++)
			good = buf->payload[i] == (uint8_t)(start + i);
		cmtspeech_dl_buffer_release(link, buf);
		return good;
	}
	return -1;
}

int ramp_run(unsigned int n)
{
	cmtspeech_t *link = cmtspeech_open();
	unsigned int ok = 0;

	if (!link)
		return 1;
	for (unsigned int i = 0; i < n; i++) {
		long next = now_ms() + PERIOD_MS;
		int r = one_frame(link, i * 37);

		if (r < 0) {
			fprintf(stderr, "ramp: frame %u did not come back, stopping\n", i + 1);
			break;
		}
		ok += r;
		sleep_until(next + 1);	/* + 1: now_ms() rounds down */
	}
	cmtspeech_close(link);
	printf("ramp: %u/%u\n", ok, n);
	return n && ok == n ? 0 : 1;
}
