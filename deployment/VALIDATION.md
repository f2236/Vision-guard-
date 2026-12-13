# Validation on 9 December 2026

Workspace: `F:\Vision_Guard\VisionGuard_FYP`.
Reviewed commit: `138c4c1ad97f7bb5c39af3b01e825e8cb9083378`.
Hardware reported by inference runtime: Intel Core i5-5300U, CPU inference, Windows x64, Python 3.12.10, Node 24.15.0.

The full clone contained all 144 tracked files with both original model checkpoints. No commit or push was made. Local secrets, dependencies, database data, generated media and OpenVINO export are ignored or outside the repository.

## Executed checks

| Check | Result |
|---|---|
| Original Python sources | All 63 parsed successfully |
| Frontend tests | 11 suites, 41 tests passed |
| Production frontend build | Passed, including the same-origin presentation build |
| Focused backend editing suite | 6 passed, 0 failed, 0 blocked |
| Focused incident/report suite | 30 passed, 0 failed, 0 blocked |
| Focused analytics suite | 13 passed, 0 failed, 0 blocked |
| Other backend checks | Workflow, rules/deletes, password reset, compliance alerts, PPE rules, restricted zones, incident persistence, glove visibility, event guard, synthetic zone analysis, incident manager, AI monitor and shutdown scripts passed |
| Backend suite count | 16 existing scripts passed; the 49 focused cases above are part of that total, not additional scripts |
| Real-model engine test | Passed separately: fixture detection equivalence, per-camera instance reuse and missing/outdated/broken/disabled OpenVINO fallback |
| AI monitor regression after webcam change | Passed: shared capture, stream/status, slow/loading AI, restricted area, cleanup and error paths |
| Presentation wrapper | SPA pages, missing static assets, API isolation, health, OpenAPI, three role logins/profiles and worker authorization checks passed |
| Public demo | Landing/login pages, API health, officer login and production JavaScript served successfully; camera-source checks recorded separately |
| Launcher | PowerShell syntax, duplicate-start guard and stop behavior against an isolated dummy process passed |

Historical reports in `backend/testing/reports` were preserved. New logs and machine-readable results are in `F:\Vision_Guard\runtime\validation`.

The first backend attempt was blocked by a native SQLAlchemy 2.1.10 extension under Windows Application Control. SQLAlchemy 2.0.23 loads successfully and was used for passing tests. Security settings were not changed.

Two pre-existing test setup defects were corrected without weakening their assertions: the incident-page mock omitted the locations list; the password-reset test expected a configurable sender name without setting/restoring it. Actual SMTP delivery was captured or disabled during tests.

## Model benchmark

A warmed 1280x720 repository calibration image, 3 warm-up calls and 15 measured detector calls per engine:

| Engine | Mean inference time | Inference throughput |
|---|---:|---:|
| PyTorch CPU | 219.2 ms | 4.56 FPS |
| OpenVINO CPU | 74.0 ms | 13.52 FPS |

Both returned six detections on that fixture, and the existing engine equivalence test passed. The initial exporter benchmark ran during other setup work and was inconsistent, so the isolated warmed benchmark above determined the local engine setting.

OpenVINO is enabled through ignored local configuration. This is a sample inference benchmark, not a real-world accuracy evaluation or an end-to-end camera FPS guarantee.

## Streaming measurements

Real model pipeline, synthetic 1280x720 video file recorded at 30 FPS, one viewer, original 1280-pixel/quality-80 streaming settings:

| Path | Client video FPS | Backend video FPS | Backend AI FPS reported at end |
|---|---:|---:|---:|
| Localhost | 29.25 | 29.4 | 13.5 |
| Public Cloudflare tunnel | 16.0 | 27.7 | 4.0 |

Local measurement received 293 frames in 10.02 seconds; public measurement received 224 frames over 14 seconds including network delays. First frame arrived in 0.06 seconds locally and 0.28 seconds over the warmed public path. Local model startup took about 3.08 seconds in that run; first-ever library/model initialization can take longer. The initial check correctly received video while AI was still starting, then the steady-state check waited for AI readiness.

Public throughput and AI rate varied under tunnel/network load. These are short synthetic-source measurements from this PC, not a sustained real-camera, mobile-network or multi-viewer test. Use localhost for the presentation display when smooth video is the priority.

## Physical webcam

The actual laptop webcam at source `0` opened and returned a 640x480 frame. No probe images were saved or published.

- Default Windows OpenCV backend: 29.78 seconds to open/read, longer than the frontend's 20-second API timeout.
- Explicit DirectShow: 1.47 seconds in the comparison.
- Application capture helper with the new local setting: 0.97 seconds.

An opt-in `VISIONGUARD_WEBCAM_BACKEND=dshow` setting was added for numeric webcam sources on Windows. Its default is `auto`; phone/network streams and file inputs retain the original capture path. Detection, tracking, rules, evidence, frame size and JPEG quality were not changed.

## Remaining limits

- The public URL is a temporary tunnel to this PC, not an independently hosted cloud backend. The PC and internet connection must remain available.
- The phone stream address has not been provided or tested.
- Actual email delivery is disabled/unverified.
- The frontend build retains four pre-existing React hook dependency warnings. Dependency deprecation warnings also remain.
- Multiple cameras/viewers, long-running endurance, real-scene detection accuracy and a browser-driven manual walkthrough were not validated.
- Monitoring depends on an active viewer, as in the original application.
- The prerecorded sample replay is explicitly labelled and is only a presentation fallback.

## Tunnel follow-up

After a reported 1033 error, the local API was healthy and the existing public tunnel had reconnected. Logs showed repeated connection drops, IPv6 unreachable-network errors and one IPv4 timeout. A replacement tunnel was tested using explicit IPv4/HTTP2; it registered with an IPv4 edge and passed two public health checks before replacing the old tunnel. The app and database were left running. This verifies recovery, not guaranteed future uptime. The launcher now checks public health and `reconnect-tunnel.ps1` provides the same recovery path.
