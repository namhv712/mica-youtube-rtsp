# YouTube Live RTSP relay

Relay a YouTube live stream over RTSP/TCP on Linux. The publisher uses yt-dlp to resolve the live HLS tracks and FFmpeg to encode H.264 Constrained Baseline video at up to 720p and AAC-LC audio. One-second keyframes and a capped video bitrate help clients start playback on slower connections. systemd restarts the publisher after failures.

## Install

Install MediaMTX, FFmpeg with `libx264`, a current Node.js runtime at `/usr/bin/node`, and `uv`. The supplied configuration was tested with MediaMTX 1.21.4 and FFmpeg 6.1.1. Use the published MediaMTX binary for your Linux architecture. [MediaMTX releases](https://github.com/bluenviron/mediamtx/releases)

Run from the repository checkout.

```bash
relay_dir="$HOME/.local/share/mica-youtube-rtsp"
config_dir="$HOME/.config/mica-youtube-rtsp"
unit_dir="$HOME/.config/systemd/user"

install -d "$relay_dir" "$config_dir" "$unit_dir"
install -m 0755 "$(command -v mediamtx)" publish.sh "$relay_dir/"
install -m 0644 mediamtx.yml "$relay_dir/"
install -m 0644 systemd/*.service "$unit_dir/"
uv venv --python 3.12 "$relay_dir/venv"
uv pip install --python "$relay_dir/venv/bin/python" 'yt-dlp[default]'
```

Set `YOUTUBE_URL` to the live stream in `~/.config/mica-youtube-rtsp/publisher.env`.

```ini
YOUTUBE_URL=https://www.youtube.com/watch?v=YOUR_VIDEO_ID
```

```bash
systemctl --user daemon-reload
systemctl --user enable --now mica-youtube-rtsp.service
loginctl enable-linger "$USER"
ffplay -rtsp_transport tcp rtsp://127.0.0.1:8554/live
```

## Listen on a network interface

Set `rtspAddress` in the installed `mediamtx.yml` to the relay host's LAN IP and TCP port. Set the publisher `ips` entry to that LAN IP and set `PUBLISH_RTSP_URL=rtsp://LAN_IP:PORT/live` in `publisher.env`. Restart the relay with `systemctl --user restart mica-youtube-rtsp.service`. If the host sits behind NAT, forward a public TCP port to the chosen LAN address and port. Viewers use `/live` with RTSP over TCP.

The configuration allows unauthenticated reading of `/live` and accepts publishing from the configured local IP. The relay carries the upstream audio as supplied, including silence.

```bash
journalctl --user -u mica-youtube-rtsp.service -u mica-youtube-publisher.service -f
```
