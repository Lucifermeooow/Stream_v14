# Stream v14

Complete Flutter RTMP broadcaster project.

## Included

- Flutter Android app.
- Camera + microphone preview.
- RTMP publishing to Red5 / a multistream ingest server.
- YouTube / Facebook / TikTok OAuth entry buttons.
- Destination switches in the UI.
- Wake lock during live streaming.
- GitHub Actions workflow that builds and uploads the APK.
- Node/Express server files for OAuth and RTMP fan-out.

## Important build choice

This version pins `rtmp_streaming: 1.0.6` and builds against Android API 36.

The previous builds using `rtmp_streaming: 1.0.8` hit an Android SDK 37 requirement in GitHub Actions. This version deliberately avoids that dependency/toolchain combination.

## GitHub

Upload the contents of this folder to the repository root.

Then:

GitHub -> Actions -> Build Stream v14 APK -> Run workflow

Download the artifact:

`stream-v14-apk`

## Streaming architecture

Phone -> RTMP -> Red5/MediaMTX/router -> YouTube/Facebook/TikTok

The APK does NOT contain platform secrets or invented stream keys.

OAuth client secrets stay on the server.

## OAuth backend

The APK expects:

- `/auth/youtube/start`
- `/auth/facebook/start`
- `/auth/tiktok/start`

The included `server/` directory contains the backend prototype and configuration examples.

Platform approval/permissions are still required for real live-streaming APIs.
