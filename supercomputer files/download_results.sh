#!/bin/bash
# Run on your Mac: copy the results from Unity and convert the .avi videos to .mp4
#   ./download_results.sh               results/        (the full runs)
#   ./download_results.sh results_quick results_quick/ (the quick test runs)
# Files land in ~/Downloads/fluid_videos/supercomputer_results/<folder>/<test>/
set -e
REMOTE="rhaddad_olin_edu@unity.rc.umass.edu"
REMOTE_DIR="/work/pi_super_olin_edu/rhaddad/class-fluid-sim/supercomputer files"
LOCAL="$HOME/Downloads/fluid_videos/supercomputer_results"
FOLDER="${1:-results}"

mkdir -p "$LOCAL"
echo "copying $REMOTE:$REMOTE_DIR/$FOLDER -> $LOCAL/$FOLDER"
# tar over ssh: copes with the space in "supercomputer files"
ssh "$REMOTE" "cd '$REMOTE_DIR' && tar cf - '$FOLDER'" | tar xf - -C "$LOCAL"

# QuickTime can't open MATLAB's Linux .avi (Motion JPEG): make an .mp4 next to each
if command -v ffmpeg >/dev/null 2>&1; then
    find "$LOCAL/$FOLDER" -name '*.avi' | while read -r f; do
        mp4="${f%.avi}.mp4"
        if [ ! -f "$mp4" ]; then
            ffmpeg -nostdin -loglevel error -i "$f" -c:v libx264 -crf 18 -pix_fmt yuv420p \
                   -vf "pad=ceil(iw/2)*2:ceil(ih/2)*2" -movflags +faststart "$mp4" && echo "  made $mp4"
        fi
    done
else
    echo "ffmpeg not found: install it (brew install ffmpeg) or open the .avi files in VLC"
fi
echo "done: $LOCAL/$FOLDER"
