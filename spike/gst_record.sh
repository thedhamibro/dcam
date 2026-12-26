#!/usr/bin/env bash
# Record webcam + default mic with GStreamer, converting to NV12 for VA-API. Usage: gst_record.sh SECONDS OUTFILE
exec timeout -s INT "$1" gst-launch-1.0 -e \
  v4l2src device=/dev/video0 ! image/jpeg,width=1280,height=720,framerate=30/1 ! queue ! jpegdec ! videoconvert ! video/x-raw,format=NV12 ! \
  vah264enc bitrate=6000 ! h264parse ! queue ! mux. \
  pulsesrc ! audioconvert ! audioresample ! audio/x-raw,rate=48000,channels=2 ! avenc_aac ! aacparse ! queue ! mux. \
  mp4mux name=mux ! filesink location="$2"
