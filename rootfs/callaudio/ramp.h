#ifndef RAMP_H
#define RAMP_H
/* Ask the modem for n test frames and check them. 0 if all came back intact, else 1. */
int ramp_run(unsigned int n);
#endif
