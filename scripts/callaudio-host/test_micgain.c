#include <math.h>
#include <string.h>
#include "check.h"
#include "micgain.h"

#define RATE 8000
static struct micgain g;
static int16_t in[2 * RATE], out[2 * RATE];

static void tone(double amplitude, int from, int to)
{
	for (int i = from; i < to; i++)
		in[i] = lrint(amplitude * sin(2 * M_PI * 440 * i / RATE));
}

static int peak(int from, int to)
{
	int p = 0;

	for (int i = from; i < to; i++)
		p = abs(out[i]) > p ? abs(out[i]) : p;
	return p;
}

static void quiet_voice_gets_30_db(void)
{
	micgain_reset(&g, RATE);
	tone(368, 0, RATE);	/* -39 dBFS */
	micgain_run(&g, in, out, RATE);
	CHECK(peak(RATE / 2, RATE) > 10800 && peak(RATE / 2, RATE) < 12000);
}

static void loud_voice_is_limited_not_clipped(void)
{
	micgain_reset(&g, RATE);
	tone(32767, 0, RATE);
	micgain_run(&g, in, out, RATE);
	CHECK(peak(0, RATE) <= 23197 && peak(RATE / 2, RATE) > 21000);
}

static void gain_comes_back(void)
{
	micgain_reset(&g, RATE);
	tone(16000, 0, RATE / 2);
	tone(368, RATE / 2, 2 * RATE);
	micgain_run(&g, in, out, 2 * RATE);
	CHECK(peak(RATE / 2 + 80, RATE / 2 + 160) < 3000);
	CHECK(peak(2 * RATE - 800, 2 * RATE) > 10800);
}

static void no_bang_when_the_microphone_starts(void)
{
	micgain_reset(&g, RATE);
	for (int i = 0; i < 2 * RATE; i++)	/* as recorded on the N9 */
		in[i] = lrint(-2600 * exp(-(i > 640 ? i - 640 : 0) / (0.16 * RATE)));
	micgain_run(&g, in, out, 2 * RATE);
	CHECK(peak(0, 2 * RATE) < 1400);
}

static void silence_stays_silence(void)
{
	micgain_reset(&g, RATE);
	memset(in, 0, sizeof(in));
	micgain_run(&g, in, out, RATE);
	CHECK(peak(0, RATE) == 0);
}

static void pieces_do_not_matter(void)
{
	static int16_t whole[RATE];

	tone(9000, 0, RATE);
	micgain_reset(&g, RATE);
	micgain_run(&g, in, whole, RATE);
	micgain_reset(&g, RATE);
	for (int i = 0, n; i < RATE; i += n) {
		n = RATE - i < 37 ? RATE - i : 37;
		micgain_run(&g, in + i, out + i, n);
	}
	CHECK(!memcmp(whole, out, sizeof(whole)));
}

int main(void)
{
	RUN(quiet_voice_gets_30_db);
	RUN(loud_voice_is_limited_not_clipped);
	RUN(gain_comes_back);
	RUN(no_bang_when_the_microphone_starts);
	RUN(silence_stays_silence);
	RUN(pieces_do_not_matter);
	return 0;
}
