#include <math.h>
#include <string.h>
#include "micgain.h"

void micgain_reset(struct micgain *g, unsigned int rate)
{
	memset(g, 0, sizeof(*g));
	g->keep = 1 - 2 * (float)M_PI * MIC_HIGHPASS_HZ / rate;
	g->release = 1000.0f / MIC_RELEASE_MS / rate;
	g->reduce = 1;
}

void micgain_run(struct micgain *g, const int16_t *in, int16_t *out, size_t n)
{
	while (n--) {
		float x = *in++, level;

		if (!g->started)
			g->in = x;	/* start from the offset, not from 0 */
		g->started = 1;
		g->out = g->keep * (g->out + x - g->in);
		g->in = x;
		level = fabsf(g->out) * MIC_GAIN;
		g->reduce += (1 - g->reduce) * g->release;
		if (level * g->reduce > MIC_LIMIT)
			g->reduce = MIC_LIMIT / level;
		*out++ = (int16_t)(g->out * MIC_GAIN * g->reduce);
	}
}
