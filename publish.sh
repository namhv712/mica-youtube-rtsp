#!/usr/bin/bash
set -euo pipefail

relay_dir="$(dirname "${BASH_SOURCE[0]}")"
source_url="${YOUTUBE_URL:?Set YOUTUBE_URL to the YouTube live URL}"
publish_url="${PUBLISH_RTSP_URL:-rtsp://127.0.0.1:8554/live}"

if ! source_data=$(/usr/bin/timeout 45s "$relay_dir/venv/bin/yt-dlp" \
  --ignore-config --no-playlist --js-runtimes node:/usr/bin/node \
  --socket-timeout 10 --extractor-retries 2 \
  -f 'bv[protocol^=m3u8][vcodec^=avc1][height<=720]+ba[protocol^=m3u8]' \
  --print '%(live_status)s' --print urls -- "$source_url"); then
  echo 'Could not resolve the YouTube live feed.' >&2
  exit 1
fi

mapfile -t source_lines <<< "$source_data"
if [[ ${#source_lines[@]} -ne 3 || ${source_lines[0]} != is_live ||
      ${source_lines[1]} != https://* || ${source_lines[2]} != https://* ]]; then
  echo 'Waiting for the original YouTube live video and audio.' >&2
  exit 1
fi

hls_options=(
  -rw_timeout 10000000 -reconnect_on_network_error 1
  -reconnect_on_http_error 429,5xx -reconnect_delay_max 4
  -live_start_index -3 -m3u8_hold_counters 8 -seg_max_retry 2
  -thread_queue_size 256 -readrate 1.03
)

exec /usr/bin/ffmpeg -nostdin -hide_banner -loglevel warning \
  -copyts -start_at_zero \
  "${hls_options[@]}" -i "${source_lines[1]}" \
  "${hls_options[@]}" -isync 0 -i "${source_lines[2]}" \
  -map 0:v:0 -map 1:a:0 \
  -c:v libx264 -preset veryfast -tune zerolatency -threads:v 4 \
  -pix_fmt yuv420p -profile:v baseline -r:v 30 -g 30 -sc_threshold 0 \
  -x264-params repeat-headers=1 -b:v 800k -maxrate 900k -bufsize 600k \
  -c:a aac -b:a 96k -muxdelay 0.1 \
  -f rtsp -rtsp_transport tcp -pkt_size 1400 "$publish_url"
