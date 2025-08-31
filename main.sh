#!/bin/bash
# usage: have a file named "input.mp4" in the same directory and then run this script through a terminal.
INPUT="input.mp4"
OUTPUT="vhs_sim"

WOBBLE_AMPL=40
WOBBLE_FREQ=60
WOBBLE_SPEED=1
BOTTOM_MARGIN=80
TOP_MULTIPLIER=0.2
LINEAR_OFFSET_MAX=10
LINEAR_OFFSET_MARGIN=10
DURATION=$(ffprobe -v error -show_entries format=duration -of csv=p=0 input.mp4)
EQS=1;
EQC=1.5;
EQG=0.7;

COStart=10
COMult=0.5
min=10;
max=110;
COTwitch=60
COTwitchAmount=2
COShiftR=$(awk -v min="$min" -v max="$max" -v random="$RANDOM" 'BEGIN {print -175/255 * ((random % (max - min + 1) + min)/100)}')
COShiftB=$(awk -v min="$min" -v max="$max" -v random="$RANDOM" 'BEGIN {print -175/255 * ((random % (max - min + 1) + min) / 100)}')
COShiftG=$(awk -v min="$min" -v max="$max" -v random="$RANDOM" 'BEGIN {print 100/255 * ((random % (max - min + 1) + min) / 100)}')
echo "COShiftR: $COShiftR"
echo "COShiftG: $COShiftG"
echo "COShiftB: $COShiftB"

VHS_FILTERS=(
    "scale=320:240"
    "setsar=1"
    "fps=29.97"
    "format=yuv420p"
     # "eq=contrast=$EQC:saturation=$EQS:gamma=$EQG"
    "boxblur=luma_radius=0:luma_power=1:chroma_radius=1:chroma_power=1"
    "hqdn3d=luma_spatial=1.5:chroma_spatial=0.5"
    "noise=c0s=5:c1s=3:c2s=3"
    "lenscorrection=k1=0.01:k2=0.0"
    geq="r='r(X + sin((Y/H*${WOBBLE_FREQ} + T*${WOBBLE_SPEED}))*(${TOP_MULTIPLIER} + (1-${TOP_MULTIPLIER})*min(1,max(0,(Y-(H-${BOTTOM_MARGIN}))/${BOTTOM_MARGIN}))) + ${LINEAR_OFFSET_MAX}*(1 - min(1,max(0,(Y-(H-${LINEAR_OFFSET_MARGIN}))/${LINEAR_OFFSET_MARGIN}))) + if(gte(random(0)*1,0.995),255,0), Y)*(1-0.05*mod(Y\,2))+ if(gte(Y,H-$COStart), $COMult * ($COShiftR) + sin(T*3.14159*$COTwitch)*$COTwitchAmount, 0)*(0.6 + 0.1*r(X-1,Y) + 0.1*r(X+1,Y) + 0.1*r(X,Y-1) + 0.1*r(X,Y+1))':\
g='g(X + sin((Y/H*${WOBBLE_FREQ} + T*${WOBBLE_SPEED}))*(${TOP_MULTIPLIER} + (1-${TOP_MULTIPLIER})*min(1,max(0,(Y-(H-${BOTTOM_MARGIN}))/${BOTTOM_MARGIN}))) + ${LINEAR_OFFSET_MAX}*(1 - min(1,max(0,(Y-(H-${LINEAR_OFFSET_MARGIN}))/${LINEAR_OFFSET_MARGIN}))) + if(gte(random(0)*1,0.995),255,0), Y)*(1-0.05*mod(Y\,2))+ if(gte(Y,H-$COStart), $COMult * ($COShiftG) + sin(T*3.14159*$COTwitch)*$COTwitchAmount, 0)*(0.6 + 0.1*g(X-1,Y) + 0.1*g(X+1,Y) + 0.1*g(X,Y-1) + 0.1*g(X,Y+1))':\
b='b(X + sin((Y/H*${WOBBLE_FREQ} + T*${WOBBLE_SPEED}))*(${TOP_MULTIPLIER} + (1-${TOP_MULTIPLIER})*min(1,max(0,(Y-(H-${BOTTOM_MARGIN}))/${BOTTOM_MARGIN}))) + ${LINEAR_OFFSET_MAX}*(1 - min(1,max(0,(Y-(H-${LINEAR_OFFSET_MARGIN}))/${LINEAR_OFFSET_MARGIN}))) + if(gte(random(0)*1,0.995),255,0), Y)*(1-0.05*mod(Y\,2))+ if(gte(Y,H-$COStart), $COMult * ($COShiftB) + sin(T*3.14159*$COTwitch)*$COTwitchAmount, 0)*(0.6 + 0.1*b(X-1,Y) + 0.1*b(X+1,Y) + 0.1*b(X,Y-1) + 0.1*b(X,Y+1))'"
)

VHS_AFILTERS="
    anoisesrc=color=white:amplitude=0.002:d=25[noise];
    [0:a][noise]amix=inputs=2:dropout_transition=0[mixed];
    [mixed]asetrate=48000*1.001,aresample=48000,lowpass=f=10000, \
    compand=attacks=5:decays=20:points=-80/-80|-30/-10|0/-3:soft-knee=6, \
    aecho=0.02:0.02:1000:0.02[aout]
"

VHS_FILTERS_STR=$(IFS=, ; echo "${VHS_FILTERS[*]}")
VHS_AFILTERS_STR=$(IFS=, ; echo "${VHS_AFILTERS[*]}")

# ffmpeg -y -i "$INPUT" -vf "$VHS_FILTERS_STR" -af "$VHS_AFILTERS_STR" -c:v libx264 -crf 18 -preset fast "$OUTPUT"
ffmpeg -y -i "$INPUT" -filter_complex \
"[0:a]asplit=2[orig][proc]; \
 [proc]asetrate=48000*1.001,aresample=48000,lowpass=f=10000, \
 compand=attacks=5:decays=50:points=-80/-80|-30/-10|0/-3:soft-knee=6, \
 aecho=0.02:0.02:1000:0.02[proc2]; \
 anoisesrc=color=white:amplitude=0.002:d=$DURATION[noise]; \
 [orig][proc2][noise]amix=inputs=3:dropout_transition=0, \
 acompressor=threshold=-20dB:ratio=4:attack=10:release=250[aout]" \
-vf "$VHS_FILTERS_STR" -map 0:v -map "[aout]" \
-c:v libx264 -crf 18 -preset fast -c:a aac -b:a 32k "${OUTPUT}.mp4"
