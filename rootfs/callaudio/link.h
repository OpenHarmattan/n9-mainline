#ifndef LINK_H
#define LINK_H
/*
 * The speech link with the modem during one call. The caller watches the descriptor, calls
 * link_tick() a few times a second, and moves sound between the two buffers and the sound card.
 */
#include <cmtspeech.h>
#include "framebuf.h"

#define LINK_ANSWER_MS 1000	/* wait this long for the modem to accept the link */
#define LINK_RECOVER_MS 5000	/* give up if the link is not back after this */
#define LINK_CLOSE_MS 1000	/* and this long for a clean end */

enum link_status { LINK_RUNNING, LINK_ENDED, LINK_FAILED };

struct link_ops {
	void (*fd)(void *data, int fd);			/* watch this one now, -1: none */
	void (*sound)(void *data, unsigned int rate);	/* streams at this rate, 0: none */
};

struct link {
	const struct link_ops *ops;
	void *data;
	cmtspeech_t *lib;
	enum link_status status;
	unsigned int rate;		/* 0: no sound now */
	int connected;
	long stopping;			/* ms: since when, 0: not */
	long opened, trouble;		/* ms: this try, and since when the link is missing */
	struct framebuf play, mic;	/* from and to the modem */
	/* totals */
	unsigned int dl, ul, ul_failed, timing, resets;
	unsigned int dl_dropped, dl_silent, ul_dropped, ul_silent;
};

void link_start(struct link *l, const struct link_ops *ops, void *data, long now_ms);
void link_readable(struct link *l, long now_ms);	/* the descriptor has something */
void link_broken(struct link *l, long now_ms);		/* the descriptor reports an error */
void link_tick(struct link *l, long now_ms);
void link_stop(struct link *l, long now_ms);		/* the call ended: LINK_ENDED follows */
const char *link_state(const struct link *l);
void link_count(struct link *l);	/* bring the totals up to date */
#endif
