#!/bin/sh
# Audio bring-up on the Debian N9, using only short, quiet test signals initially.
# Usage: scripts/audio-test.sh quick|speaker|mic|duplex|headphones|earpiece|pipewire [--keep]
#   quick: regression check, two quiet speaker tones and one question, about a minute.
#   speaker: full gain calibration, about 15 minutes.
#   earpiece: find the level for calls, about a minute. Phone away from the ear for the first tone.
# Optional AUDIO_MUSIC: an owner-selected 48 kHz WAV for the speaker music check.
# shellcheck disable=SC2016
set -eu
cd "$(dirname "$0")/.."
MODE=${1:-}
case "$MODE" in quick|speaker|mic|duplex|headphones|earpiece|pipewire) ;; *) echo "usage: $0 quick|speaker|mic|duplex|headphones|earpiece|pipewire [--keep]" >&2; exit 2 ;; esac
shift
KEEP=0
if [ "${1:-}" = --keep ]; then KEEP=1; shift; fi
[ "$#" = 0 ] || exit 2
ssh_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
# Keep SSH from reading answers intended for the local listening prompts.
ph() { ssh_phone "$@" </dev/null; }
REL=$(ls build/modules/lib/modules)
[ "$(ph uname -r)" = "$REL" ] || { echo "phone kernel differs from build/modules ($REL)" >&2; exit 1; }
OUT=build/hw/audio-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
log() { echo "$(date +%T) $*" | tee -a "$OUT/notes.txt"; }
ask() {
    printf '%s [y/N] ' "$1"
    read -r answer || answer=n
    echo "$(date +%T) Q: $1 A: $answer" >>"$OUT/notes.txt"
    [ "$answer" = y ]
}
SPEAKER_CARD=
REMOTE=
STOPPED=0
mix() { ph "amixer -c '$CARD' cset name='$1' '$2'" >>"$OUT/mixer.log"; }
speaker_off() {
    if [ -n "$SPEAKER_CARD" ]; then
        ph "amixer -c '$SPEAKER_CARD' cset name='PredriveR Mixer AudioR2' off; amixer -c '$SPEAKER_CARD' cset name='PredriveR Mixer AudioL2' off; amixer -c '$SPEAKER_CARD' cset name='Earpiece Mixer AudioL2' off" >>"$OUT/mixer.log" 2>&1 || true
    fi
}
cleanup() {
    # WirePlumber owns the UCM routes in PipeWire mode. Leave them enabled;
    # DAPM powers down the amplifier when the stream suspends.
    if [ "$MODE" != pipewire ]; then
        speaker_off
    fi
    if [ -n "$REMOTE" ]; then
        ph "rm -rf '$REMOTE'" >/dev/null 2>&1 || true
    fi
    if [ "$STOPPED" = 1 ]; then
        ph 'systemctl --user -M n9@ start pipewire.socket pipewire wireplumber' >/dev/null 2>&1 || true
    fi
    if [ "$KEEP" = 0 ]; then
        log "powering off"
        ph 'echo 4 >/sys/class/graphics/fb0/blank; systemctl poweroff' >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
CARD_NAME=n9-twl5031
[ "$MODE" != headphones ] || CARD_NAME=n9-dac33
CARD=$(ph "awk '/ - ${CARD_NAME}[[:space:]]*\$/ {print \$1; exit}' /proc/asound/cards")
case "$CARD" in ''|*[!0-9]*) log "missing ALSA card $CARD_NAME"; exit 1 ;; esac
SPEAKER_CARD=$(ph 'awk "/ - n9-twl5031[[:space:]]*\$/ {print \$1; exit}" /proc/asound/cards')
REMOTE=$(ph 'mktemp -d /tmp/n9-audio.XXXXXX')
ph "chmod 755 '$REMOTE'"
ph 'mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug'
amp() {
    ph 'awk "/^gpiochip/ {twl = /twl4030/} twl && /\|enable[[:space:]]/ {print}" /sys/kernel/debug/gpio' | tee -a "$OUT/amp-gpio.txt"
}
amp_log() { state=$(amp); log "amplifier $1: ${state:-unknown}"; }
if [ "$MODE" != pipewire ]; then
    STOPPED=1
    ph 'systemctl --user -M n9@ stop wireplumber pipewire.socket pipewire'
    speaker_off
fi
ph dmesg >"$OUT/dmesg-before.txt"
ph 'aplay -l; arecord -l' >"$OUT/cards.txt"
ph "amixer -c '$CARD' contents" >"$OUT/mixer-before.txt"
amp_log before

speaker_gain() {
    # Set gains before enabling the output path. Never play with an unknown gain.
    mix 'DAC2 Digital Coarse Playback Volume' '0,0'
    mix 'DAC2 Digital Fine Playback Volume' "$1,$1"
    mix 'DAC2 Analog Playback Volume' '12,12'
    mix 'DAC2 Analog Playback Switch' 'on,on'
    mix 'PreDriv Playback Volume' '1,1'
    mix 'PredriveR Mixer AudioR2' on
    mix 'PredriveR Mixer AudioL2' on
}
ear_gain() {
    # As in the UCM file. speaker_off ran before: the loudspeaker's mixers are off.
    mix 'DAC2 Digital Coarse Playback Volume' '0,0'
    mix 'DAC2 Digital Fine Playback Volume' "$1,$1"
    mix 'DAC2 Analog Playback Volume' '12,12'
    mix 'DAC2 Analog Playback Switch' 'on,on'
    mix 'Earpiece Playback Volume' 1
    mix 'Earpiece Mixer AudioL2' on
}
mic_gain() {
    mix 'TX1 Capture Route' Digimic0
    # Gain 10 clipped on louder speech; gain 6 passed the duplex retest.
    mix 'TX1 Digital Capture Volume' '6,6'
}
play_file() {
    ssh_phone "cat >'$REMOTE/play.wav'" <"$1"
    amp_log before-play
    if [ "$MODE" = pipewire ]; then
        ph "runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000 pw-play -P '{ state.restore-props = false }' --volume 0.3 '$REMOTE/play.wav'" >"$OUT/$2-play.log" 2>&1 &
    else
        ph "aplay -d 60 -D hw:$CARD,0 '$REMOTE/play.wav'" >"$OUT/$2-play.log" 2>&1 &
    fi
    player=$!
    sleep 1
    amp_log during-play
    wait "$player"
    # The amplifier goes off some seconds after the stream closes.
    ph 'for i in $(seq 24); do
            awk "/^gpiochip/ {twl = /twl4030/} twl && /\|enable[[:space:]]/ && / out lo/ {f = 1} END {exit !f}" /sys/kernel/debug/gpio && break
            sleep 0.5
        done'
    amp_log after-play
}
tone() {
    log "playing $1 dBFS, $2 Hz, $3 seconds, $4 channel(s)"
    python3 -I scripts/audio_tool.py tone "$2" "$3" "$1" "$4" >"$OUT/$5.wav"
    play_file "$OUT/$5.wav" "$5"
}
record_result() {
    ph "cat '$REMOTE/record.wav'" >"$OUT/record.wav"
    python3 -I scripts/audio_tool.py analyse "$OUT/record.wav" | tee "$OUT/record-levels.json"
}
record() {
    log "recording 10 seconds"
    if [ "$MODE" = pipewire ]; then
        ph "chown n9 '$REMOTE'; runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000 timeout -s INT 10 pw-record --rate 48000 --channels 2 --format s16 '$REMOTE/record.wav'" >"$OUT/record.log" 2>&1 || [ "$?" = 124 ]
    else
        ph "arecord -D hw:$CARD,0 -f S16_LE -r 48000 -c 2 -d 10 '$REMOTE/record.wav'" >"$OUT/record.log" 2>&1
    fi
    record_result
}
case "$MODE" in
quick)
    # Quiet source; 63 is the gain approved by ear on v37 and v42a.
    for fine in 33 63; do
        speaker_gain "$fine"
        tone -20 1000 2 both "quick-fine$fine"
    done
    [ "$(grep -c ' out hi' "$OUT/amp-gpio.txt")" = 2 ] || log 'FAIL: amplifier was not on for both tones'
    case $(tail -n 1 "$OUT/amp-gpio.txt") in *' out lo'*) ;; *) log 'FAIL: amplifier still on' ;; esac
    ask 'Were both tones audible and clean?' || log 'FAIL: by ear'
    ;;
speaker)
    speaker_gain 33
    tone -20 1000 2 both speaker-fine33
    if ask 'Was the first tone audible and clean?'; then
        fine=33
        while [ "$fine" -lt 63 ]; do
            next=$((fine + 6))
            [ "$next" -le 63 ] || next=63
            ask "Increase the quiet tone to fine $next?" || break
            speaker_gain "$next"
            tone -20 1000 2 both "speaker-fine$next"
            ask 'Was this tone clean and comfortable?' || break
            fine=$next
        done
        # A full-scale source needs its own calibration from the low gain.
        fine=33
        speaker_gain "$fine"
        approved=
        while ask "Play full-scale tone at fine $fine?"; do
            tone 0 1000 1 both "speaker-full-fine$fine"
            ask 'Was this tone clean and comfortable?' || break
            approved=$fine
            [ "$fine" -lt 63 ] || break
            fine=$((fine + 3))
            speaker_gain "$fine"
        done
        if [ -n "$approved" ]; then
            log "SPK_FINE=$approved"
            if [ -n "${AUDIO_MUSIC:-}" ] && ask 'Play the selected music at 12 dB below the approved gain?'; then
                speaker_gain "$((approved - 12))"
                play_file "$AUDIO_MUSIC" music
            fi
        fi
    fi
    ;;
earpiece)
    # -12 dBFS: about as loud as a voice from the modem gets.
    fine=33
    approved=
    while :; do
        ear_gain "$fine"
        tone -12 1000 2 both "ear-fine$fine"
        if grep -q ' out hi' "$OUT/amp-gpio.txt"; then log 'FAIL: the loudspeaker amplifier was on'; break; fi
        ask "Fine $fine: comfortable at the ear, NOT too loud?" || break
        approved=$fine
        [ "$fine" -lt 63 ] || break
        fine=$((fine + 6))
        [ "$fine" -le 63 ] || fine=63
    done
    log "EAR_FINE=${approved:-none}"
    ;;
mic)
    mic_gain
    if ask 'Ready to speak for 10 seconds?'; then record; fi
    ;;
duplex)
    mic_gain
    speaker_gain 33
    python3 -I scripts/audio_tool.py tone 1000 10 -20 both >"$OUT/duplex.wav"
    ssh_phone "cat >'$REMOTE/play.wav'" <"$OUT/duplex.wav"
    if ask 'Ready to speak while a quiet tone plays?'; then
        amp_log before-duplex
        # Start both PCM streams together on the phone, after transferring the tone.
        ph "arecord -D hw:$CARD,0 -f S16_LE -r 48000 -c 2 -d 10 '$REMOTE/record.wav' >'$REMOTE/record.log' 2>&1 & rec=\$!
            aplay -D hw:$CARD,0 '$REMOTE/play.wav' >'$REMOTE/play.log' 2>&1 & play=\$!
            sleep 1; grep -A1 twl4030 /sys/kernel/debug/gpio
            rc=0; wait \"\$rec\" || rc=1; wait \"\$play\" || rc=1
            sleep 12; grep -A1 twl4030 /sys/kernel/debug/gpio
            cat '$REMOTE/record.log' '$REMOTE/play.log'; exit \"\$rc\"" >"$OUT/duplex.log"
        record_result
    fi
    ;;
headphones)
    # The DAC33 control is inverted: ALSA value 127 means 0 dB.
    mix 'DAC Digital Playback Volume' '127,127'
    mix 'DAC Digital Playback Switch' 'on,on'
    step=2
    mix 'TPA6140A2 Headphone Playback Volume' "$step"
    if ask 'Headphones connected and ready for the first quiet tone?'; then
        tone -20 1000 2 both hp-step2
        if ask 'Was it audible and comfortable?'; then
            while [ "$step" -lt 21 ]; do
                next=$((step + 2))
                [ "$next" -le 21 ] || next=21
                ask "Increase headphone gain to step $next?" || break
                mix 'TPA6140A2 Headphone Playback Volume' "$next"
                tone -20 1000 2 both "hp-step$next"
                ask 'Still clean and comfortable?' || break
                step=$next
            done
            mix 'TPA6140A2 Headphone Playback Volume' "$step"
            if ask 'Check left and right channels at the last accepted step?'; then
                tone -20 440 2 left hp-left
                tone -20 440 2 right hp-right
            fi
        fi
    fi
    ;;
pipewire)
    ph 'runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000 wpctl status' | tee "$OUT/wpctl.txt"
    if ask 'Ready to check the configured PipeWire output at low volume?'; then tone -20 1000 2 both pipewire; fi
    if ask 'Ready to record 10 seconds?'; then record; fi
    ;;
esac
ph "amixer -c '$CARD' contents" >"$OUT/mixer-after.txt"
ph dmesg >"$OUT/dmesg-after.txt"
# Compare complete lines so a wrapped dmesg ring does not hide new messages.
awk 'NR==FNR {seen[$0]=1; next} !($0 in seen)' "$OUT/dmesg-before.txt" "$OUT/dmesg-after.txt" >"$OUT/dmesg-new.txt"
log "new audio/DMA warnings: $(grep -Eic 'underflow|overflow|xrun|omap-mcbsp|dma' "$OUT/dmesg-new.txt" || true)"
log "results: $OUT"
