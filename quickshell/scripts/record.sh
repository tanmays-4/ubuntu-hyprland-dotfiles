#!/bin/sh
# usage: record.sh full|area [audio]
DIR="$HOME/Videos/Recordings"
mkdir -p "$DIR"
FILE="$DIR/rec-$(date +%Y-%m-%d_%H-%M-%S).mp4"
GEO=""
if [ "$1" = "area" ]; then
    GEO=$(slurp) || exit 1
fi
AUDIO=""
if [ "$2" = "audio" ]; then
    SINK=$(wpctl inspect @DEFAULT_AUDIO_SINK@ | sed -n 's/.*node.name = "\(.*\)"/\1/p' | head -1)
    [ -n "$SINK" ] && AUDIO="--audio=$SINK.monitor"
fi
notify-send -a Recorder "Recording started" "Press Windows + Alt + R to stop"
if [ -n "$GEO" ]; then
    wf-recorder -g "$GEO" $AUDIO -c libx264 -p preset=veryfast -p crf=23 -f "$FILE"
else
    wf-recorder $AUDIO -c libx264 -p preset=veryfast -p crf=23 -f "$FILE"
fi
notify-send -a Recorder "Recording saved" "$(basename "$FILE")"
