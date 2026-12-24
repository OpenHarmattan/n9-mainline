#include <string.h>
#include "framebuf.h"

void fb_reset(struct framebuf *fb, unsigned int rate)
{
	memset(fb, 0, sizeof(*fb));
	fb->frame = rate / 50;
}

void fb_write(struct framebuf *fb, const int16_t *s, size_t n)
{
	size_t max = FB_MAX_FRAMES * fb->frame;

	while (n--) {
		unsigned int level = *s < 0 ? -*s : *s;

		if (level > fb->peak)
			fb->peak = level;
		if (fb->fill == max) {
			fb->head = (fb->head + fb->frame) % max;
			fb->fill -= fb->frame;
			fb->dropped_frames++;
		}
		fb->data[(fb->head + fb->fill++) % max] = *s++;
	}
}

size_t fb_read(struct framebuf *fb, int16_t *s, size_t n)
{
	size_t max = FB_MAX_FRAMES * fb->frame, got = 0;

	if (fb->fill >= FB_START_FRAMES * fb->frame)
		fb->running = 1;
	while (fb->running && got < n && fb->fill) {
		s[got++] = fb->data[fb->head];
		fb->head = (fb->head + 1) % max;
		fb->fill--;
	}
	if (got < n) {
		fb->running = 0;
		memset(s + got, 0, (n - got) * sizeof(*s));
		fb->silent_samples += n - got;
		fb->silent_frames += fb->silent_samples / fb->frame;
		fb->silent_samples %= fb->frame;
	}
	return got;
}
