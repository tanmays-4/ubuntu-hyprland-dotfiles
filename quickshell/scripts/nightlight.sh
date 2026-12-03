#!/bin/sh
# usage: nightlight.sh on|off|toggle|status
TEMP=4000
running() { pgrep -x hyprsunset >/dev/null || pgrep -x gammastep >/dev/null; }
start() {
    if command -v hyprsunset >/dev/null; then setsid hyprsunset -t "$TEMP" >/dev/null 2>&1 &
    else setsid gammastep -O "$TEMP" >/dev/null 2>&1 &
    fi
}
stop() { pkill -x hyprsunset; pkill -x gammastep; }
case "$1" in
    on)     running || start ;;
    off)    stop ;;
    toggle) if running; then stop; else start; fi ;;
    *)      running && echo on || echo off ;;
esac
