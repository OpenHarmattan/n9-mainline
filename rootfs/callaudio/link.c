#include <string.h>
#include "link.h"

/* Forget the sound of this rate, but not its counts. */
static void set_rate(struct link *l, unsigned int rate)
{
	if (rate == l->rate)
		return;
	link_count(l);
	l->rate = rate;
	fb_reset(&l->play, rate ? rate : 8000);
	fb_reset(&l->mic, rate ? rate : 8000);
	l->ops->sound(l->data, rate);
}

static void hang(struct link *l)
{
	set_rate(l, 0);
	l->connected = 0;
	if (!l->lib)
		return;
	l->ops->fd(l->data, -1);
	cmtspeech_close(l->lib);
	l->lib = NULL;
}

static void finish(struct link *l, enum link_status status)
{
	hang(l);
	l->status = status;
}

static void try_open(struct link *l, long now)
{
	l->opened = now;
	l->lib = cmtspeech_open();
	if (!l->lib)
		return;
	l->ops->fd(l->data, cmtspeech_descriptor(l->lib));
	cmtspeech_state_change_call_status(l->lib, true);
}

static void lost(struct link *l, long now)
{
	l->resets++;
	hang(l);
	if (l->stopping)
		l->status = LINK_ENDED;
	else if (!l->trouble)
		l->trouble = now;
}

void link_start(struct link *l, const struct link_ops *ops, void *data, long now)
{
	memset(l, 0, sizeof(*l));
	l->ops = ops;
	l->data = data;
	fb_reset(&l->play, 8000);
	fb_reset(&l->mic, 8000);
	l->trouble = now;
	try_open(l, now);
}

static void uplink(struct link *l)
{
	cmtspeech_buffer_t *buf;

	if (cmtspeech_ul_buffer_acquire(l->lib, &buf)) {
		l->ul_failed++;
		return;
	}
	fb_read(&l->mic, (int16_t *)buf->payload, buf->pcount / 2);
	buf->frame_flags = CMTSPEECH_DATA_TYPE_VALID;
	if (cmtspeech_ul_buffer_release(l->lib, buf))
		l->ul_failed++;
	else
		l->ul++;
}

static void downlink(struct link *l)
{
	cmtspeech_buffer_t *buf;

	if (cmtspeech_dl_buffer_acquire(l->lib, &buf))
		return;
	if (l->rate) {
		l->dl++;
		fb_write(&l->play, (const int16_t *)buf->payload, buf->pcount / 2);
	}
	cmtspeech_dl_buffer_release(l->lib, buf);
	/* Answering each frame puts both directions on the modem's clock. */
	if (l->rate && cmtspeech_protocol_state(l->lib) == CMTSPEECH_STATE_ACTIVE_DLUL)
		uplink(l);
}

static void control(struct link *l, long now)
{
	cmtspeech_event_t e;

	if (cmtspeech_read_event(l->lib, &e))
		return;
	switch (e.msg_type) {
	case CMTSPEECH_EVENT_RESET:
		lost(l, now);
		return;
	case CMTSPEECH_TIMING_CONFIG_NTF:
		l->timing++;
		return;
	case CMTSPEECH_SPEECH_CONFIG_REQ:
		/* Also a new rate in a running call. */
		if (l->stopping || !e.msg.speech_config_req.speech_data_stream)
			set_rate(l, 0);
		else
			set_rate(l, e.msg.speech_config_req.sample_rate == CMTSPEECH_SAMPLE_RATE_16KHZ ?
				 16000 : 8000);
		return;
	case CMTSPEECH_SSI_CONFIG_RESP:
		if (e.state == CMTSPEECH_STATE_CONNECTED) {
			l->connected = 1;
			l->trouble = 0;
		} else if (l->stopping && e.state == CMTSPEECH_STATE_DISCONNECTED) {
			finish(l, LINK_ENDED);
		}
		return;
	}
}

void link_readable(struct link *l, long now)
{
	int flags = 0;

	if (!l->lib || cmtspeech_check_pending(l->lib, &flags) <= 0)
		return;
	if (flags & CMTSPEECH_EVENT_DL_DATA)
		downlink(l);
	if (flags & CMTSPEECH_EVENT_CONTROL)
		control(l, now);
}

void link_broken(struct link *l, long now)
{
	lost(l, now);
}

void link_tick(struct link *l, long now)
{
	if (l->status != LINK_RUNNING)
		return;
	if (l->stopping) {
		if (now - l->stopping >= LINK_CLOSE_MS)
			finish(l, LINK_ENDED);
	} else if (l->trouble && now - l->trouble >= LINK_RECOVER_MS) {
		finish(l, LINK_FAILED);
	} else if (!l->lib) {
		try_open(l, now);
	} else if (!l->connected && now - l->opened >= LINK_ANSWER_MS) {
		hang(l);
		try_open(l, now);
	}
}

void link_stop(struct link *l, long now)
{
	if (l->status != LINK_RUNNING || l->stopping)
		return;
	l->stopping = now;
	set_rate(l, 0);
	if (!l->lib || !l->connected)
		finish(l, LINK_ENDED);
	else
		cmtspeech_state_change_call_status(l->lib, false);
}

const char *link_state(const struct link *l)
{
	if (l->status == LINK_ENDED)
		return "ended";
	if (l->status == LINK_FAILED)
		return "failed";
	if (l->stopping)
		return "ending";
	if (!l->connected)
		return "connecting";
	return l->rate ? "sound" : "connected";
}

void link_count(struct link *l)
{
	l->dl_dropped += l->play.dropped_frames;
	l->dl_silent += l->play.silent_frames;
	l->ul_dropped += l->mic.dropped_frames;
	l->ul_silent += l->mic.silent_frames;
	l->play.dropped_frames = l->play.silent_frames = 0;
	l->mic.dropped_frames = l->mic.silent_frames = 0;
}
