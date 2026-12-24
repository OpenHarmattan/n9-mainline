/* n9-callpipe --ramp against a fake modem that answers like the real one: with a ramp request of
 * its own, then the ramp. */
#include <pthread.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <cmtspeech.h>
#include "check.h"
#include "fakedev.h"
#include "ramp.h"

static struct { int corrupt, silent, reset; } bad;	/* the ping this happens at, -1: none */
static volatile int pings, uplinks, min_gap_us, done;

static long now_us(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1000000L + t.tv_nsec / 1000;
}

static void *modem(void *arg)
{
	long last = 0;
	uint32_t c;

	(void)arg;
	while (!done) {
		uint8_t f[328] = { 0 };
		int i = pings;

		if (fake_modem < 0) {
			usleep(100);
			continue;
		}
		c = fake_next(20);
		if (c == CS_TX_DATA_READY)
			uplinks++;
		if (c >> 24 != (CMTSPEECH_TEST_RAMP_PING << 4 | 1))
			continue;
		if (last && now_us() - last < min_gap_us)
			min_gap_us = now_us() - last;
		last = now_us();
		pings++;
		if (i == bad.silent)
			continue;
		if (i == bad.reset) {
			fake_send(CS_ERROR | CS_ERR_PEER_RESET);
			continue;
		}
		fake_send((uint32_t)CMTSPEECH_TEST_RAMP_PING << 28 | 1 << 24 | 2 << 16 | 7 << 8 | 81);
		for (int k = 0; k < 324; k++)
			f[4 + k] = (c >> 8) + k;
		f[200] ^= i == bad.corrupt;
		fake_downlink(f, sizeof(f));
	}
	return NULL;
}

static int run(int n, char *out, size_t len)
{
	pthread_t t;
	int rc, p[2], keep = dup(1);
	ssize_t got;

	pings = uplinks = done = 0;
	min_gap_us = 1000000;
	CHECK(!pipe(p));
	fflush(stdout);
	dup2(p[1], 1);
	pthread_create(&t, NULL, modem, NULL);
	rc = ramp_run(n);
	fflush(stdout);
	dup2(keep, 1);
	close(keep);
	close(p[1]);
	done = 1;
	pthread_join(t, NULL);
	got = read(p[0], out, len - 1);
	out[got > 0 ? got : 0] = 0;
	close(p[0]);
	return rc;
}

static char out[4096];

static void test_all_frames_intact(void)
{
	bad.corrupt = bad.silent = bad.reset = -1;
	CHECK(run(20, out, sizeof(out)) == 0);
	CHECK(!strcmp(out, "ramp: 20/20\n"));
	CHECK(pings == 20 && uplinks == 20);
}

/* Back to back pings reset the modem. */
static void test_pings_are_20_ms_apart(void)
{
	bad.corrupt = bad.silent = bad.reset = -1;
	CHECK(run(10, out, sizeof(out)) == 0);
	CHECK(min_gap_us > 15000);
}

static void test_corrupt_frame(void)
{
	bad.silent = bad.reset = -1;
	bad.corrupt = 2;
	CHECK(run(5, out, sizeof(out)) == 1);
	CHECK(!strcmp(out, "ramp: 4/5\n"));
}

/* No more pings then: the modem may be in trouble. */
static void test_missing_frame_ends_the_test(void)
{
	bad.corrupt = bad.reset = -1;
	bad.silent = 3;
	CHECK(run(10, out, sizeof(out)) == 1);
	CHECK(!strcmp(out, "ramp: 3/10\n"));
	CHECK(pings == 4);
}

static void test_reset_ends_the_test(void)
{
	bad.corrupt = bad.silent = -1;
	bad.reset = 1;
	CHECK(run(10, out, sizeof(out)) == 1);
	CHECK(!strcmp(out, "ramp: 1/10\n"));
	CHECK(pings == 2);
}

static void quiet(int priority, const char *message, va_list args)
{
	(void)priority, (void)message, (void)args;
}

int main(void)
{
	cmtspeech_set_trace_handler(quiet);
	RUN(test_all_frames_intact);
	RUN(test_pings_are_20_ms_apart);
	RUN(test_corrupt_frame);
	RUN(test_missing_frame_ends_the_test);
	RUN(test_reset_ends_the_test);
	return 0;
}
