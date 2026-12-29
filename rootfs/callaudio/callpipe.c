/*
 * n9-callpipe: the N9's speech link during a call, on top of Nokia's libcmtspeechdata.
 *
 *   n9-callpipe --sink NODE_NAME --source NODE_NAME
 *       Carries the sound of a call between the modem and two PipeWire nodes until SIGTERM, then
 *       closes the link. A line "sink NODE_NAME" on stdin moves the other side's voice there; if a
 *       node disappears, its stream waits in silence. Writes one line of JSON to stderr every 5 s, and at the end.
 *       Exit codes: 0 ended by SIGTERM, 1 could not start, 3 the modem is gone, 4 PipeWire is gone.
 *
 *   n9-callpipe --ramp N
 *       N test frames from the modem, no call or SIM needed. Prints "ramp: OK/N", exits 0 if all
 *       came back intact, else 1.
 *
 * CMTSPEECHDEBUG=io,trace shows the protocol messages. Sound is never stored or logged.
 */
#include <getopt.h>
#include <math.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <cmtspeech.h>
#include <pipewire/pipewire.h>
#include <spa/param/audio/format-utils.h>
#include <spa/utils/result.h>
#include "link.h"
#include "micgain.h"
#include "ramp.h"

#define TICK_MS 200
#define REPORT_MS 5000
#define MIC_CHANNELS 2

/* Everything runs in this one loop, the stream callbacks included. */
static struct pw_main_loop *loop;
static struct pw_core *core;
static struct pw_stream *play, *mic;
static struct spa_source *link_io, *commands;
static struct link call;
static struct micgain gain;
static const char *source;
static char sink[256];
static long reported;
static int lost_pipewire, ramping;

static long now_ms(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1000L + t.tv_nsec / 1000000;
}

static void trace(int priority, const char *message, va_list args)
{
	/* The modem answers a ramp request with one of its own, which the library serves but
	 * does not expect. */
	if (ramping && strstr(message, "FAILED PROTOCOL ASSERT"))
		return;
	fputs(priority == CMTSPEECH_TRACE_ERROR ? "cmtspeech: error: " : "cmtspeech: ", stderr);
	vfprintf(stderr, message, args);
	fputc('\n', stderr);
}

static double take_peak_db(struct framebuf *fb)
{
	double db = fb->peak ? 20 * log10(fb->peak / 32768.0) : -99;

	fb->peak = 0;
	return db;
}

static void report(void)
{
	double dl_db = take_peak_db(&call.play), ul_db = take_peak_db(&call.mic);

	link_count(&call);
	fprintf(stderr, "{\"state\": \"%s\", \"rate\": %u, \"dl\": %u, \"ul\": %u, "
		"\"dl_dropped\": %u, \"dl_silent\": %u, \"ul_dropped\": %u, \"ul_silent\": %u, "
		"\"dl_peak_db\": %.1f, \"ul_peak_db\": %.1f, \"fill_ms\": %u, "
		"\"ul_failed\": %u, \"timing\": %u, \"resets\": %u}\n",
		link_state(&call), call.rate, call.dl, call.ul,
		call.dl_dropped, call.dl_silent, call.ul_dropped, call.ul_silent,
		dl_db, ul_db, (unsigned int)(call.play.fill * 20 / call.play.frame),
		call.ul_failed, call.timing, call.resets);
}

static void quit_if_done(void)
{
	if (call.status != LINK_RUNNING || lost_pipewire)
		pw_main_loop_quit(loop);
}

/* Streams */

static void on_play(void *data)
{
	struct pw_buffer *b = pw_stream_dequeue_buffer(play);
	struct spa_data *d;
	uint32_t n;

	(void)data;
	if (!b)
		return;
	d = &b->buffer->datas[0];
	if (d->data) {
		n = d->maxsize / sizeof(int16_t);
		if (b->requested && b->requested < n)
			n = b->requested;
		fb_read(&call.play, d->data, n);
		d->chunk->offset = 0;
		d->chunk->stride = sizeof(int16_t);
		d->chunk->size = n * sizeof(int16_t);
	}
	pw_stream_queue_buffer(play, b);
}

/* The N9's right microphone is dull, 15 to 28 dB weaker than the left one above 2500 Hz. Mixed in, it
 * takes the consonants away, so only the left one is sent. */
static void on_mic(void *data)
{
	struct pw_buffer *b = pw_stream_dequeue_buffer(mic);
	struct spa_data *d;

	(void)data;
	if (!b)
		return;
	d = &b->buffer->datas[0];
	if (d->data) {
		uint32_t off = SPA_MIN(d->chunk->offset, d->maxsize);
		uint32_t size = SPA_MIN(d->chunk->size, d->maxsize - off);

		const int16_t *in = SPA_PTROFF(d->data, off, int16_t);
		size_t frames = size / (MIC_CHANNELS * sizeof(int16_t));
		int16_t voice[320];

		while (frames) {
			size_t n = SPA_MIN(frames, SPA_N_ELEMENTS(voice));

			for (size_t i = 0; i < n; i++)
				voice[i] = in[i * MIC_CHANNELS];
			micgain_run(&gain, voice, voice, n);
			fb_write(&call.mic, voice, n);
			in += n * MIC_CHANNELS;
			frames -= n;
		}
	}
	pw_stream_queue_buffer(mic, b);
}

static void on_stream_state(void *data, enum pw_stream_state old, enum pw_stream_state state, const char *error)
{
	(void)old;
	if (state == PW_STREAM_STATE_ERROR) {
		fprintf(stderr, "callpipe: %s stream: %s\n", (const char *)data, error ? error : "error");
		lost_pipewire = 1;
		quit_if_done();
	}
}

static const struct pw_stream_events play_events = {
	PW_VERSION_STREAM_EVENTS, .process = on_play, .state_changed = on_stream_state,
};

static const struct pw_stream_events mic_events = {
	PW_VERSION_STREAM_EVENTS, .process = on_mic, .state_changed = on_stream_state,
};

static struct pw_stream *open_stream(enum pw_direction dir, unsigned int rate)
{
	static struct spa_hook hooks[2];
	int out = dir == PW_DIRECTION_OUTPUT;
	const char *name = out ? "n9-call-playback" : "n9-call-capture";
	uint8_t buf[1024];
	struct spa_pod_builder b = SPA_POD_BUILDER_INIT(buf, sizeof(buf));
	const struct spa_pod *params[1];
	struct pw_stream *s;

	s = pw_stream_new(core, name, pw_properties_new(
		PW_KEY_MEDIA_TYPE, "Audio",
		PW_KEY_MEDIA_CATEGORY, out ? "Playback" : "Capture",
		PW_KEY_MEDIA_ROLE, "Communication",
		PW_KEY_NODE_NAME, name,
		PW_KEY_TARGET_OBJECT, out ? sink : source,
		/* Without the target, wait in silence: a call must not end up in another
		 * output, such as a Bluetooth speaker. n9-callaudio moves the stream. */
		"node.dont-fallback", "true",
		"node.linger", "true",
		/* No volume or target remembered from an earlier call. */
		"state.restore-props", "false",
		"state.restore-target", "false",
		NULL));
	if (!s)
		return NULL;
	pw_stream_update_properties(s, &SPA_DICT_INIT_ARRAY(((struct spa_dict_item[]) {
		SPA_DICT_ITEM_INIT(PW_KEY_NODE_LATENCY, rate == 16000 ? "320/16000" : "160/8000") })));
	memset(&hooks[out], 0, sizeof(hooks[out]));
	pw_stream_add_listener(s, &hooks[out], out ? &play_events : &mic_events,
			       (void *)(out ? "playback" : "capture"));
	params[0] = spa_format_audio_raw_build(&b, SPA_PARAM_EnumFormat, out ?
		&SPA_AUDIO_INFO_RAW_INIT(
			.format = SPA_AUDIO_FORMAT_S16_LE, .rate = rate, .channels = 1,
			.position = { SPA_AUDIO_CHANNEL_MONO }) :
		&SPA_AUDIO_INFO_RAW_INIT(
			.format = SPA_AUDIO_FORMAT_S16_LE, .rate = rate, .channels = MIC_CHANNELS,
			.position = { SPA_AUDIO_CHANNEL_FL, SPA_AUDIO_CHANNEL_FR }));
	/* No RT_PROCESS: the process callbacks come from our loop, not from a thread. */
	if (pw_stream_connect(s, dir, PW_ID_ANY, PW_STREAM_FLAG_AUTOCONNECT | PW_STREAM_FLAG_MAP_BUFFERS,
			      params, 1) < 0) {
		pw_stream_destroy(s);
		return NULL;
	}
	return s;
}

/* Commands on stdin. A new sink gets a new stream: the old one's target is fixed. */
static void on_command(void *data, int fd, uint32_t mask)
{
	static char line[sizeof(sink)];
	static size_t len;
	ssize_t n = 0;
	char *end;

	(void)data;
	if (mask & SPA_IO_IN)
		n = read(fd, line + len, sizeof(line) - 1 - len);
	if (n <= 0) {
		pw_loop_destroy_source(pw_main_loop_get_loop(loop), commands);
		return;
	}
	len += n;
	line[len] = 0;
	while ((end = strchr(line, '\n'))) {
		*end = 0;
		if (!strncmp(line, "sink ", 5) && strcmp(line + 5, sink)) {
			snprintf(sink, sizeof(sink), "%s", line + 5);
			if (play) {
				pw_stream_destroy(play);
				play = open_stream(PW_DIRECTION_OUTPUT, call.rate);
				lost_pipewire |= !play;
			}
		}
		len -= end + 1 - line;
		memmove(line, end + 1, len + 1);
	}
	if (len == sizeof(line) - 1)
		len = 0;
}

/* The link asks for sound at a rate, or for none. */
static void on_link_sound(void *data, unsigned int rate)
{
	(void)data;
	if (play)
		pw_stream_destroy(play);
	if (mic)
		pw_stream_destroy(mic);
	play = mic = NULL;
	if (!rate || lost_pipewire)
		return;
	play = open_stream(PW_DIRECTION_OUTPUT, rate);
	micgain_reset(&gain, rate);
	mic = open_stream(PW_DIRECTION_INPUT, rate);
	if (!play || !mic) {
		fputs("callpipe: cannot open the streams\n", stderr);
		lost_pipewire = 1;
	}
}

/* Link */

static void on_link_io(void *data, int fd, uint32_t mask)
{
	(void)data, (void)fd;
	if (mask & SPA_IO_IN)
		link_readable(&call, now_ms());
	else if (mask & (SPA_IO_ERR | SPA_IO_HUP))
		link_broken(&call, now_ms());
	quit_if_done();
}

static void on_link_fd(void *data, int fd)
{
	struct pw_loop *l = pw_main_loop_get_loop(loop);

	(void)data;
	if (link_io)
		pw_loop_destroy_source(l, link_io);
	link_io = fd < 0 ? NULL : pw_loop_add_io(l, fd, SPA_IO_IN | SPA_IO_ERR | SPA_IO_HUP, false, on_link_io, NULL);
}

static const struct link_ops link_ops = { on_link_fd, on_link_sound };

static void on_tick(void *data, uint64_t expirations)
{
	long now = now_ms();

	(void)data, (void)expirations;
	link_tick(&call, now);
	if (now - reported >= REPORT_MS) {
		reported = now;
		report();
	}
	quit_if_done();
}

static void on_signal(void *data, int signr)
{
	(void)data, (void)signr;
	link_stop(&call, now_ms());
	quit_if_done();
}

static void on_core_error(void *data, uint32_t id, int seq, int res, const char *message)
{
	(void)data, (void)seq;
	fprintf(stderr, "callpipe: PipeWire: %s (%s)\n", message, spa_strerror(res));
	if (id == PW_ID_CORE && res == -EPIPE) {
		lost_pipewire = 1;
		quit_if_done();
	}
}

static const struct pw_core_events core_events = { PW_VERSION_CORE_EVENTS, .error = on_core_error };

static int pipe_run(void)
{
	struct timespec tick = { 0, TICK_MS * 1000000L };
	struct pw_context *context;
	struct spa_hook hook;
	struct spa_source *timer;
	struct pw_loop *l;
	sigset_t signals;
	int rc;

	/* Before PipeWire starts threads: they inherit this. SIGTERM must reach on_signal(), a thread
	 * that does not block it would end the process and leave the modem's link open. */
	sigemptyset(&signals);
	sigaddset(&signals, SIGTERM);
	sigaddset(&signals, SIGINT);
	sigprocmask(SIG_BLOCK, &signals, NULL);

	pw_init(NULL, NULL);
	loop = pw_main_loop_new(NULL);
	if (!loop)
		return 1;
	l = pw_main_loop_get_loop(loop);
	context = pw_context_new(l, NULL, 0);
	core = context ? pw_context_connect(context, NULL, 0) : NULL;
	if (!core) {
		fputs("callpipe: no connection to PipeWire\n", stderr);
		return 1;
	}
	spa_zero(hook);
	pw_core_add_listener(core, &hook, &core_events, NULL);
	pw_loop_add_signal(l, SIGTERM, on_signal, NULL);
	pw_loop_add_signal(l, SIGINT, on_signal, NULL);
	commands = pw_loop_add_io(l, STDIN_FILENO, SPA_IO_IN | SPA_IO_ERR | SPA_IO_HUP, false, on_command, NULL);
	timer = pw_loop_add_timer(l, on_tick, NULL);
	pw_loop_update_timer(l, timer, &tick, &tick, false);

	reported = now_ms();
	link_start(&call, &link_ops, NULL, reported);
	pw_main_loop_run(loop);

	report();
	rc = call.status == LINK_ENDED ? 0 : call.status == LINK_FAILED ? 3 : 4;
	/* PipeWire went away in a running call. */
	if (rc == 4) {
		link_stop(&call, now_ms());
		if (call.lib)
			cmtspeech_close(call.lib);
	}
	return rc;
}

static int usage(void)
{
	fputs("usage: n9-callpipe --sink NODE_NAME --source NODE_NAME | --ramp N\n", stderr);
	return 2;
}

int main(int argc, char **argv)
{
	static const struct option opts[] = {
		{ "ramp", required_argument, NULL, 'r' },
		{ "sink", required_argument, NULL, 'o' },
		{ "source", required_argument, NULL, 'i' },
		{ 0 }
	};
	int c, ramp = 0;

	while ((c = getopt_long(argc, argv, "", opts, NULL)) != -1) {
		if (c == 'r')
			ramp = atoi(optarg);
		else if (c == 'o')
			snprintf(sink, sizeof(sink), "%s", optarg);
		else if (c == 'i')
			source = optarg;
		else
			return usage();
	}
	if (optind != argc || (ramp > 0) == (*sink && source) || (ramp > 0 && (*sink || source)))
		return usage();
	cmtspeech_init();
	cmtspeech_set_trace_handler(trace);
	if (ramp > 0) {
		ramping = 1;
		return ramp_run(ramp);
	}
	return pipe_run();
}
