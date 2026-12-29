#ifndef MICGAIN_H
#define MICGAIN_H
/*
 * The microphone's level in a call. At the shared setting of the microphone a voice peaks near
 * -39 dBFS, too quiet for the other side. +24 dB was still about 10 dB below a normal phone.
 *
 * The high-pass also removes the offset that the microphone has for about a second after it is
 * switched on: -21 dBFS, a bang with the gain. The limiter keeps loud voices from clipping.
 */
#include <stddef.h>
#include <stdint.h>

#define MIC_GAIN 32.0f		/* +30 dB */
#define MIC_LIMIT 23197.0f	/* -3 dBFS */
#define MIC_HIGHPASS_HZ 100
#define MIC_RELEASE_MS 200	/* back to the full gain after something loud */

struct micgain {
	float keep, release;	/* filter constants for the rate */
	float in, out;		/* last samples of the high-pass */
	float reduce;		/* the limiter: 1 = full gain */
	int started;
};

void micgain_reset(struct micgain *g, unsigned int rate);
void micgain_run(struct micgain *g, const int16_t *in, int16_t *out, size_t n);
#endif
