/* libcmtspeechdata with our patches, against a fake /dev/cmt_speech.
 * One test per process (argv[1]), so that a crash names its test. */
#include <string.h>
#include <cmtspeech.h>
#include "check.h"
#include "fakedev.h"

#define CTRL(type) ((uint32_t)(type) << 28 | 1 << 24)

static cmtspeech_t *lib;

static int pending(void)
{
	int flags = 0;

	CHECK(cmtspeech_check_pending(lib, &flags) >= 0);
	return flags;
}

static cmtspeech_event_t event(void)
{
	cmtspeech_event_t e;

	CHECK(pending() & CMTSPEECH_EVENT_CONTROL);
	CHECK(cmtspeech_read_event(lib, &e) == 0);
	return e;
}

/* Up to the first downlink frame at 8 kHz. */
static void start_call(unsigned int layout)
{
	lib = cmtspeech_open();
	CHECK(lib);
	cmtspeech_state_change_call_status(lib, true);
	CHECK(fake_next(100) >> 28 == CMTSPEECH_SSI_CONFIG_REQ);
	fake_send(CTRL(CMTSPEECH_SSI_CONFIG_RESP) | layout << 8);
	CHECK(event().state == CMTSPEECH_STATE_CONNECTED);
	fake_send(CTRL(CMTSPEECH_SPEECH_CONFIG_REQ) | 1 << 11 | CMTSPEECH_SAMPLE_RATE_8KHZ << 2);
	CHECK(event().state == CMTSPEECH_STATE_ACTIVE_DL);
	CHECK(FAKE_CFG->buf_size == 324);
}

static void make_frame(uint8_t *f)
{
	memset(f, 0, 4);
	for (int i = 0; i < 320; i++)
		f[4 + i] = i * 3;
}

static void check_downlink(int swapped)
{
	uint8_t f[324];
	cmtspeech_buffer_t *b;

	make_frame(f);
	for (int n = 0; n < 7; n++) {
		f[4] = n;
		fake_downlink(f, sizeof(f));
		CHECK(pending() & CMTSPEECH_EVENT_DL_DATA);
		CHECK(cmtspeech_dl_buffer_acquire(lib, &b) == 0);
		CHECK(b->pcount == 320);
		for (int i = 0; i < 320; i++)
			CHECK(b->payload[i] == f[4 + (swapped ? i ^ 2 : i)]);
		CHECK(cmtspeech_dl_buffer_release(lib, b) == 0);
	}
}

static void test_downlink_in_order(void)
{
	start_call(CMTSPEECH_SAMPLE_LAYOUT_INORDER_LE);
	check_downlink(0);
}

static void test_downlink_swapped(void)
{
	start_call(CMTSPEECH_SAMPLE_LAYOUT_SWAPPED_LE);
	check_downlink(1);
}

/* "No preference" means swapped. */
static void test_downlink_no_preference(void)
{
	start_call(CMTSPEECH_SAMPLE_LAYOUT_NO_PREF);
	check_downlink(1);
}

static void test_timing_has_the_kernel_timestamp(void)
{
	cmtspeech_event_t e;

	start_call(CMTSPEECH_SAMPLE_LAYOUT_INORDER_LE);
	memset(&FAKE_CFG->tstamp_rx_ctrl, 0xff, 32);
	FAKE_CFG->tstamp_rx_ctrl.tv_sec = 7;
	FAKE_CFG->tstamp_rx_ctrl.tv_nsec = 9;
	fake_send(CTRL(CMTSPEECH_TIMING_CONFIG_NTF) | 5 << 10);
	e = event();
	CHECK(e.state == CMTSPEECH_STATE_ACTIVE_DLUL);
	CHECK(e.msg.timing_config_ntf.msec == 5);
	CHECK(e.msg.timing_config_ntf.tstamp.tv_sec == 7);
	CHECK(e.msg.timing_config_ntf.tstamp.tv_nsec == 9);
}

/* The modem answers a ramp request with one of its own, which the library must serve. */
static void test_ramp(void)
{
	cmtspeech_buffer_t *b;
	uint8_t f[328] = { 0 }, *tx;

	lib = cmtspeech_open();
	CHECK(lib);
	CHECK(cmtspeech_test_data_ramp_req(lib, 0xf0, 81) == 0);
	CHECK(fake_next(100) == (CTRL(CMTSPEECH_TEST_RAMP_PING) | 2 << 16 | 0xf0 << 8 | 81));
	fake_send(CTRL(CMTSPEECH_TEST_RAMP_PING) | 2 << 16 | 0x33 << 8 | 81);
	pending();
	CHECK(fake_next(100) == CS_TX_DATA_READY);
	tx = fake_page + FAKE_CFG->tx_offsets[0];
	for (int i = 0; i < 324; i++)
		CHECK(tx[4 + i] == (uint8_t)(0x33 + i));
	for (int i = 0; i < 324; i++)
		f[4 + i] = 0xf0 + i;
	fake_downlink(f, sizeof(f));
	CHECK(pending() & CMTSPEECH_EVENT_DL_DATA);
	CHECK(cmtspeech_dl_buffer_acquire(lib, &b) == 0);
	CHECK(b->pcount == 324 && !memcmp(b->payload, f + 4, 324));
}

int main(int argc, char **argv)
{
#define T(t) if (argc > 1 && !strcmp(argv[1], #t)) { RUN(t); return 0; }
	T(test_downlink_in_order)
	T(test_downlink_swapped)
	T(test_downlink_no_preference)
	T(test_timing_has_the_kernel_timestamp)
	T(test_ramp)
	return 2;
}
