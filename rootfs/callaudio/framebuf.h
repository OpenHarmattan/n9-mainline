#ifndef FRAMEBUF_H
#define FRAMEBUF_H
/*
 * Sound between two clocks: the modem's and the sound card's. Mono S16, not thread safe.
 *
 * Reads start once FB_START_FRAMES are gathered, and again after running dry. Above FB_MAX_FRAMES
 * the oldest frame is dropped, so the delay never grows.
 */
#include <stddef.h>
#include <stdint.h>

#define FB_MAX_FRAMES 5		/* 100 ms: more than this is dropped */
#define FB_START_FRAMES 2	/* 40 ms gathered before the first read, and again after running dry */
#define FB_MAX_FRAME 320	/* 20 ms at 16 kHz */

struct framebuf {
	int16_t data[FB_MAX_FRAMES * FB_MAX_FRAME];
	size_t frame;		/* samples in 20 ms */
	size_t head, fill;	/* oldest sample, number of samples */
	int running;		/* gathered enough, reads give sound */
	/* counts since fb_reset() or since the reader cleared them */
	unsigned int dropped_frames;
	unsigned int silent_frames;
	unsigned int silent_samples;	/* less than a frame of silence, not yet in silent_frames */
	unsigned int peak;		/* largest absolute sample written, 0 to 32768 */
};

void fb_reset(struct framebuf *fb, unsigned int rate);	/* 8000 or 16000: frame = rate / 50 samples */
void fb_write(struct framebuf *fb, const int16_t *s, size_t n);
/* Always fills n, silence if short; returns real samples */
size_t fb_read(struct framebuf *fb, int16_t *s, size_t n);
#endif
