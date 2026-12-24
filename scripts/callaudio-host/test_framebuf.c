#include <string.h>
#include "check.h"
#include "framebuf.h"

static struct framebuf fb;
static int16_t in[320], out[640];
static int16_t next;

/* n samples that count up over all writes: 1, 2, 3 ... */
static void put(size_t n)
{
	for (size_t i = 0; i < n; i++)
		in[i] = ++next;
	fb_write(&fb, in, n);
}

static void fresh(unsigned int rate)
{
	fb_reset(&fb, rate);
	next = 0;
	memset(out, 0x55, sizeof(out));
}

static int all_zero(const int16_t *s, size_t n)
{
	while (n--)
		if (*s++)
			return 0;
	return 1;
}

static void starts_after_two_frames(void)
{
	fresh(8000);
	put(160);
	CHECK(fb_read(&fb, out, 160) == 0);
	CHECK(all_zero(out, 160));
	CHECK(fb.fill == 160);
	put(160);
	CHECK(fb_read(&fb, out, 160) == 160);
	CHECK(out[0] == 1 && out[159] == 160);
}

static void short_read_is_silence_not_garbage(void)
{
	fresh(8000);
	put(160);
	put(160);
	CHECK(fb_read(&fb, out, 400) == 320);
	CHECK(out[319] == 320 && all_zero(out + 320, 80));
	CHECK(fb.silent_frames == 0);
	fb_read(&fb, out, 80);
	CHECK(fb.silent_frames == 1);	/* 80 + 80 samples */
}

static void overflow_drops_oldest(void)
{
	fresh(8000);
	for (int i = 0; i < 1000; i++) {
		put(160);
		CHECK(fb.fill <= FB_MAX_FRAMES * 160);
		if (i >= 10) {
			CHECK(fb_read(&fb, out, 160) == 160);
			CHECK(out[159] == (int16_t)(out[0] + 159));
		}
	}
	/* 1000 written, 990 read, 4 left after the last read */
	CHECK(fb.fill == 4 * 160);
	CHECK(fb.dropped_frames == 6);
	while (fb.fill)
		fb_read(&fb, out, 160);
	CHECK(out[159] == next);
}

static void runs_dry_then_gathers_again(void)
{
	fresh(8000);
	put(160);
	put(160);
	fb_read(&fb, out, 320);
	CHECK(fb_read(&fb, out, 160) == 0);
	put(160);
	CHECK(fb_read(&fb, out, 160) == 0);
	put(160);
	CHECK(fb_read(&fb, out, 160) == 160);
	CHECK(out[0] == 321);
}

static void rate_change_empties(void)
{
	fresh(8000);
	put(160);
	put(160);
	put(160);
	fb_reset(&fb, 16000);
	CHECK(fb.fill == 0 && fb.frame == 320);
	next = 0;
	put(320);
	CHECK(fb_read(&fb, out, 320) == 0);
	put(320);
	CHECK(fb_read(&fb, out, 320) == 320);
	CHECK(out[0] == 1);
}

static void peak_of_silence(void)
{
	static const int16_t loud[3] = { 5, -32768, 7 };

	fresh(8000);
	memset(in, 0, sizeof(in));
	fb_write(&fb, in, 160);
	CHECK(fb.peak == 0);
	fb_write(&fb, loud, 3);
	CHECK(fb.peak == 32768);
}

int main(void)
{
	RUN(starts_after_two_frames);
	RUN(short_read_is_silence_not_garbage);
	RUN(overflow_drops_oldest);
	RUN(runs_dry_then_gathers_again);
	RUN(rate_change_empties);
	RUN(peak_of_silence);
	return 0;
}
