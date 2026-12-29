# Call sound

`n9-callpipe` (C) moves the sound of a call between the modem and PipeWire, and `callaudio.py` runs it.
Both are GPL-2.0-only, like the rest of this repository.

`cmtspeech-*.patch` change **libcmtspeechdata**, Nokia's library for the speech link to the modem. It is
LGPL-2.1, from https://gitlab.com/libcmtspeechdata/libcmtspeechdata, and the patches have the same licence.
`scripts/build-callaudio.sh` downloads it at a fixed commit, patches it and links it into `n9-callpipe`.
