/* n9-callpipe with a fake modem in the same process: a call at 8 kHz, then at 16 kHz, with a tone
 * from the other side. Used by pipe-test.sh. */
#include <math.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <cmtspeech.h>
#include "fakedev.h"

#define CTRL(type) ((uint32_t)(type) << 28 | 1 << 24)

int callpipe_main(int argc, char **argv);

static unsigned int peak;	/* of the uplink */

static void speech(int on, unsigned int code)
{
	fake_send(CTRL(CMTSPEECH_SPEECH_CONFIG_REQ) | on << 11 | code << 2);
}

/* Take what the library sent: note the level of uplink frames, answer requests for the link. */
static void serve(void)
{
	uint32_t c;

	while ((c = fake_next(0))) {
		if (c >> 28 == CMTSPEECH_SSI_CONFIG_REQ && c >> 24 & 1)
			fake_send(CTRL(CMTSPEECH_SSI_CONFIG_RESP) | CMTSPEECH_SAMPLE_LAYOUT_INORDER_LE << 8);
		if ((c & CS_CMD_MASK) == CS_TX_DATA_READY) {
			int16_t *s = (int16_t *)(fake_page + FAKE_CFG->tx_offsets[c & CS_PARAM_MASK]);

			for (unsigned int i = 2; i < FAKE_CFG->buf_size / 2; i++)
				if ((unsigned int)abs(s[i]) > peak)
					peak = abs(s[i]);
		}
	}
}

static void talk(unsigned int rate, int seconds)
{
	struct timespec t;
	unsigned int n = rate / 50, k = 0;

	speech(1, rate == 16000 ? CMTSPEECH_SAMPLE_RATE_16KHZ : CMTSPEECH_SAMPLE_RATE_8KHZ);
	usleep(20000);
	fake_send(CTRL(CMTSPEECH_UPLINK_CONFIG_NTF));
	clock_gettime(CLOCK_MONOTONIC, &t);
	for (int f = 0; f < seconds * 50; f++) {
		int16_t s[322] = { 0 };

		for (unsigned int i = 0; i < n; i++)
			s[2 + i] = lrint(8000 * sin(2 * M_PI * 440 * k++ / rate));
		fake_downlink((uint8_t *)s, 4 + n * 2);
		serve();
		t.tv_nsec += 20000000;
		if (t.tv_nsec >= 1000000000) {
			t.tv_nsec -= 1000000000;
			t.tv_sec++;
		}
		clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &t, NULL);
	}
}

static void *modem(void *arg)
{
	(void)arg;
	while (fake_modem < 0)
		usleep(1000);
	usleep(50000);
	serve();
	usleep(50000);
	talk(8000, 6);
	fprintf(stderr, "uplink peak at 8 kHz: %u\n", peak);
	peak = 0;
	talk(16000, 4);
	fprintf(stderr, "uplink peak at 16 kHz: %u\n", peak);
	kill(getpid(), SIGTERM);
	usleep(100000);
	speech(0, 0);
	for (;;) {
		usleep(10000);
		serve();
	}
	return NULL;
}

int main(int argc, char **argv)
{
	sigset_t term;
	pthread_t t;

	/* As in the real program, only the main thread handles signals. */
	sigemptyset(&term);
	sigaddset(&term, SIGTERM);
	pthread_sigmask(SIG_BLOCK, &term, NULL);
	pthread_create(&t, NULL, modem, NULL);
	return callpipe_main(argc, argv);
}
