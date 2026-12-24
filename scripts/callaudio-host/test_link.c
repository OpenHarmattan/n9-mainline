/* The speech link of a call against a fake modem. Time is ours, so nothing waits. */
#include <poll.h>
#include <string.h>
#include "check.h"
#include "fakedev.h"
#include "link.h"

#define CTRL(type) ((uint32_t)(type) << 28 | 1 << 24)
/* in-order samples, protocol version 1, on or off */
#define SSI_OFF (CTRL(CMTSPEECH_SSI_CONFIG_REQ) | CMTSPEECH_SAMPLE_LAYOUT_INORDER_LE << 8 | 1 << 1)
#define SSI_ON (SSI_OFF | 1)
#define SSI_OK (CTRL(CMTSPEECH_SSI_CONFIG_RESP) | CMTSPEECH_SAMPLE_LAYOUT_INORDER_LE << 8)

static struct link l;
static int fd;
static unsigned int rate, sounds;	/* the last sound() call, and how many */
static long now;

static void on_fd(void *data, int f)
{
	CHECK(data == &l);
	fd = f;
}

static void on_sound(void *data, unsigned int r)
{
	CHECK(data == &l);
	rate = r;
	sounds++;
}

static const struct link_ops ops = { on_fd, on_sound };

static void pump(void)
{
	struct pollfd p = { .events = POLLIN };

	while ((p.fd = fd) >= 0 && poll(&p, 1, 0) == 1)
		link_readable(&l, now);
}

/* The next protocol message to the modem; uplink frames are not one. */
static uint32_t told(void)
{
	uint32_t c;

	while ((c = fake_next(0)) && !(c >> 24 & 1))
		;
	return c;
}

static void say(uint32_t cmd)
{
	fake_send(cmd);
	pump();
}

static void speech(int on, unsigned int code)
{
	say(CTRL(CMTSPEECH_SPEECH_CONFIG_REQ) | on << 11 | code << 2);
}

static void dial(void)
{
	while (fake_modem >= 0 && fake_next(0))
		;
	fake_refuse = 0;
	fake_opens = sounds = rate = 0;
	fd = -1;
	now = 1000;
	link_start(&l, &ops, &l, now);
	CHECK(fd >= 0);
	CHECK(told() == SSI_ON);
}

static void answered(void)
{
	dial();
	say(SSI_OK);
	CHECK(sounds == 0);
	speech(1, CMTSPEECH_SAMPLE_RATE_8KHZ);
	CHECK(sounds == 1 && rate == 8000);
	say(CTRL(CMTSPEECH_UPLINK_CONFIG_NTF));
	while (told())
		;
}

static void frame(int value, int samples)
{
	int16_t f[322];

	for (int i = 0; i < samples + 2; i++)
		f[i] = value;
	fake_downlink((uint8_t *)f, 4 + samples * 2);
	pump();
}

static void hang_up(void)
{
	int sound = l.rate != 0;

	link_stop(&l, now);
	if (sound)
		speech(0, 0);
	say(SSI_OK);
	CHECK(l.status == LINK_ENDED && fd == -1);
}

static void downlink_reaches_the_buffer(void)
{
	int16_t out[320];

	answered();
	frame(11, 160);
	frame(12, 160);
	CHECK(l.dl == 2);
	CHECK(fb_read(&l.play, out, 320) == 320);
	CHECK(out[0] == 11 && out[159] == 11 && out[160] == 12);
	hang_up();
}

static void one_uplink_frame_per_downlink_frame(void)
{
	int16_t mic[320], *tx;
	uint32_t c;

	answered();
	for (int i = 0; i < 320; i++)
		mic[i] = 1000 + i;
	fb_write(&l.mic, mic, 320);
	for (int n = 0; n < 2; n++) {
		frame(0, 160);
		c = fake_next(0);
		CHECK((c & CS_CMD_MASK) == CS_TX_DATA_READY);
		tx = (int16_t *)(fake_page + FAKE_CFG->tx_offsets[c & CS_PARAM_MASK]);
		/* rate, length and "valid" in the header */
		CHECK((tx[0] & 0x3f) == (CMTSPEECH_DATA_LENGTH_20MS << 4 | CMTSPEECH_SAMPLE_RATE_8KHZ << 2 |
					 CMTSPEECH_DATA_TYPE_VALID));
		CHECK(tx[2] == 1000 + n * 160 && tx[161] == 1159 + n * 160);
		CHECK(!fake_next(0));
	}
	CHECK(l.ul == 2);
	hang_up();
}

static void no_uplink_before_the_modem_wants_it(void)
{
	dial();
	say(SSI_OK);
	speech(1, CMTSPEECH_SAMPLE_RATE_8KHZ);
	while (told())
		;
	frame(1, 160);
	CHECK(l.dl == 1 && l.ul == 0 && !fake_next(0));
	hang_up();
}

static void rate_change_in_a_call(void)
{
	answered();
	frame(1, 160);
	speech(1, CMTSPEECH_SAMPLE_RATE_16KHZ);
	CHECK(sounds == 2 && rate == 16000);
	CHECK(l.play.fill == 0 && l.play.frame == 320 && l.mic.frame == 320);
	frame(2, 320);
	CHECK(l.dl == 2 && l.play.fill == 320);
	/* the same rate again: the streams stay */
	speech(1, CMTSPEECH_SAMPLE_RATE_16KHZ);
	CHECK(sounds == 2);
	hang_up();
}

static void sound_stops_and_starts_within_a_call(void)
{
	answered();
	speech(0, 0);
	CHECK(sounds == 2 && rate == 0 && l.status == LINK_RUNNING);
	speech(1, CMTSPEECH_SAMPLE_RATE_8KHZ);
	CHECK(sounds == 3 && rate == 8000);
	hang_up();
}

static void clean_end(void)
{
	answered();
	link_stop(&l, now);
	CHECK(rate == 0);		/* silent at once */
	frame(5, 160);
	CHECK(l.play.fill == 0 && l.status == LINK_RUNNING);
	speech(0, 0);
	CHECK(told() == (CTRL(CMTSPEECH_SPEECH_CONFIG_RESP)));
	CHECK(told() == SSI_OFF);
	CHECK(l.status == LINK_RUNNING);
	say(SSI_OK);
	CHECK(l.status == LINK_ENDED && fd == -1);
}

static void end_without_an_answer(void)
{
	answered();
	link_stop(&l, now);
	now += LINK_CLOSE_MS - 1;
	link_tick(&l, now);
	CHECK(l.status == LINK_RUNNING);
	now += 1;
	link_tick(&l, now);
	CHECK(l.status == LINK_ENDED && fd == -1);
}

static void reset_opens_again(void)
{
	answered();
	say(CS_ERROR | CS_ERR_PEER_RESET);
	CHECK(rate == 0 && l.resets == 1);
	now += 200;
	link_tick(&l, now);
	CHECK(fake_opens == 2 && fd >= 0 && told() == SSI_ON);
	say(SSI_OK);
	speech(1, CMTSPEECH_SAMPLE_RATE_8KHZ);
	CHECK(rate == 8000);
	now += LINK_RECOVER_MS * 2;
	link_tick(&l, now);
	CHECK(l.status == LINK_RUNNING);
	hang_up();
}

static void reset_by_a_modem_message_opens_again(void)
{
	answered();
	say(CTRL(CMTSPEECH_RESET_CONN_REQ));
	CHECK(rate == 0 && l.resets == 1);
	now += 200;
	link_tick(&l, now);
	CHECK(told() == SSI_ON);
	say(SSI_OK);
	hang_up();
}

static void reset_without_recovery_fails(void)
{
	long t;

	answered();
	fake_refuse = 1;
	say(CS_ERROR | CS_ERR_PEER_RESET);
	t = now;
	while (now < t + LINK_RECOVER_MS - 200) {
		now += 200;
		link_tick(&l, now);
		CHECK(l.status == LINK_RUNNING);
	}
	now += 200;
	link_tick(&l, now);
	CHECK(l.status == LINK_FAILED && fd == -1);
}

/* A modem that never accepts the link is asked again, then given up. */
static void deaf_modem_fails(void)
{
	dial();
	while (l.status == LINK_RUNNING && now < 20000) {
		now += 200;
		link_tick(&l, now);
	}
	CHECK(l.status == LINK_FAILED);
	CHECK(now == 1000 + LINK_RECOVER_MS);
	CHECK(fake_opens >= 3 && fake_opens <= 6);
}

static void stop_while_the_modem_is_away(void)
{
	answered();
	fake_refuse = 1;
	say(CS_ERROR | CS_ERR_PEER_RESET);
	link_stop(&l, now);
	CHECK(l.status == LINK_ENDED);
}

static void totals_survive_a_rate_change(void)
{
	answered();
	for (int i = 0; i < FB_MAX_FRAMES + 3; i++)
		frame(1, 160);
	speech(1, CMTSPEECH_SAMPLE_RATE_16KHZ);
	for (int i = 0; i < FB_MAX_FRAMES + 1; i++)
		frame(1, 320);
	link_count(&l);
	link_count(&l);
	CHECK(l.dl == 2 * FB_MAX_FRAMES + 4 && l.dl_dropped == 4);
	hang_up();
}

static void quiet(int priority, const char *message, va_list args)
{
	(void)priority, (void)message, (void)args;
}

int main(void)
{
	cmtspeech_set_trace_handler(quiet);
	RUN(downlink_reaches_the_buffer);
	RUN(one_uplink_frame_per_downlink_frame);
	RUN(no_uplink_before_the_modem_wants_it);
	RUN(rate_change_in_a_call);
	RUN(sound_stops_and_starts_within_a_call);
	RUN(clean_end);
	RUN(end_without_an_answer);
	RUN(reset_opens_again);
	RUN(reset_by_a_modem_message_opens_again);
	RUN(reset_without_recovery_fails);
	RUN(deaf_modem_fails);
	RUN(stop_while_the_modem_is_away);
	RUN(totals_survive_a_rate_change);
	return 0;
}
