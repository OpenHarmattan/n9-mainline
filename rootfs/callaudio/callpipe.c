/*
 * n9-callpipe: the N9's speech link during a call, on top of Nokia's libcmtspeechdata.
 *
 *   n9-callpipe --ramp N    N test frames from the modem, no call or SIM needed.
 *                           Prints "ramp: OK/N", exits 0 if all came back intact, else 1.
 *
 * CMTSPEECHDEBUG=io,trace shows the protocol messages. Sound is never logged.
 */
#include <getopt.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <cmtspeech.h>
#include "ramp.h"

static int ramping;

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

static int usage(void)
{
	fputs("usage: n9-callpipe --ramp N\n", stderr);
	return 2;
}

int main(int argc, char **argv)
{
	static const struct option opts[] = {
		{ "ramp", required_argument, NULL, 'r' },
		{ 0 }
	};
	int c, ramp = 0;

	while ((c = getopt_long(argc, argv, "", opts, NULL)) != -1) {
		if (c != 'r')
			return usage();
		ramp = atoi(optarg);
	}
	if (optind != argc || ramp <= 0)
		return usage();
	cmtspeech_init();
	cmtspeech_set_trace_handler(trace);
	ramping = 1;
	return ramp_run(ramp);
}
