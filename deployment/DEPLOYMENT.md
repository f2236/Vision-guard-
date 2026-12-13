# Presentation demo

The presentation build serves React and the original FastAPI API together through one URL. Camera capture, AI inference, PostgreSQL and evidence remain on this PC, where the laptop webcam and phone on local Wi-Fi are reachable. The application screens, models and safety logic are unchanged.

Project: `F:\Vision_Guard\VisionGuard_FYP`.
Private runtime, database, logs and credentials: `F:\Vision_Guard\runtime`.

## Open the app

The current public URL is saved in `F:\Vision_Guard\runtime\demo-url.txt`.

Local fallback: http://127.0.0.1:8765.
Logins: `F:\Vision_Guard\runtime\demo-accounts.json` contains the admin, officer and worker emails and their generated passwords. Keep this file private.

Use the officer account for **Live Video Feed**. Use the admin account to manage cameras, locations and safety rules. Passwords and all application data belong to the new local demo database; the existing PostgreSQL service and original databases were not changed.

## Start or restart before the presentation

Open PowerShell and run:

```powershell
powershell -ExecutionPolicy Bypass -File F:\Vision_Guard\VisionGuard_FYP\deployment\start-demo.ps1 -Public
```

The script starts the dedicated local database when necessary, starts the app in the background and creates a free temporary HTTPS tunnel. It prints the new public URL and saves it in `runtime\demo-url.txt`.

If the demo is already running, use its saved URL. To restart it:

```powershell
powershell -ExecutionPolicy Bypass -File F:\Vision_Guard\VisionGuard_FYP\deployment\stop-demo.ps1
powershell -ExecutionPolicy Bypass -File F:\Vision_Guard\VisionGuard_FYP\deployment\start-demo.ps1 -Public
```

Keep the PC plugged in, awake and online. A new tunnel gets a different public URL. Do not print a QR code or presentation slide containing an old URL; get the current link shortly before presenting.

For a local-only demo without internet, omit `-Public`. The localhost app still works with the locally installed dependencies and database. Cloudflare Quick Tunnels are temporary development links with no uptime guarantee; see the [official limitations](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/).

## Cameras

- The demo database includes **Laptop webcam (source 0)** and **Prerecorded sample replay (fallback)**. The worker is assigned to the Presentation Demo location.
- Laptop webcam: source type `WEBCAM`, stream source `0` (or the actual device index). Allow camera access in Windows and close apps that hold the device.
- Phone: keep it and this PC on the same Wi-Fi, then configure the phone camera app's HTTP/RTSP stream URL in **Admin > Cameras**. Use a stable LAN address. The phone stream URL is not yet supplied or verified.
- Select the camera in **Officer > Live Video Feed**. Monitoring starts while a viewer watches and stops shortly after the last viewer leaves; the existing app is not an unattended, always-on monitor.
- A sample replay, if configured, is explicitly a prerecorded fallback. It is not a live-camera accuracy test.

## Performance and evidence

The original system already separates video delivery from AI processing and shares a camera capture between viewers. Start with one camera and one viewer. Video is capped at 1280 pixels wide and up to 30 FPS; this is a configured maximum rather than a guarantee.

An OpenVINO FP32 export was generated locally without replacing the PyTorch checkpoints. The existing real-model equivalence and fallback tests pass on the repository calibration image. The faster engine is selected in ignored `backend/.env`. See `VALIDATION.md` for actual measurements and their limits.

Remote MJPEG consumes the PC's upload bandwidth. Use the localhost URL for the presentation screen when internet is unreliable; share the HTTPS URL for remote access. Do not route MJPEG through a serverless function or a buffering proxy.

Evidence persists under `backend/ai_module/evidence`; PostgreSQL data is in `runtime/postgres-data`. Back up both if you want to keep demo incidents.

## Configuration and troubleshooting

The local `VISIONGUARD_WEBCAM_BACKEND=dshow` setting avoids the measured slow Windows webcam startup. Its default is `auto`, and it does not alter phone/file sources or frame quality.

The ignored `backend/.env` contains a random signing secret and the connection to the dedicated `visionguard_demo` database on `127.0.0.1:55432`. The database is for local testing and uses trust authentication; never expose its port. The pre-existing PostgreSQL service is separate.

The ignored `frontend/.env.production.local` sets `REACT_APP_API_BASE_URL=/api`. Build changes with:

```powershell
cd F:\Vision_Guard\VisionGuard_FYP\frontend
npm.cmd run build
```

Then restart the demo. `deployment/server.py` mounts the unchanged API at `/api`, serves the production build and handles React Router page refreshes. It forwards startup/shutdown to the API and runs one Uvicorn process so camera registries and the compliance scheduler are not duplicated.

- App startup: `runtime/demo-server-error.log`.
- HTTP requests: `runtime/demo-server.log`.
- Tunnel errors: `runtime/tunnel-stderr.log`.
- Current link: `runtime/demo-url.txt`.
- API health: http://127.0.0.1:8765/api/health.
- API documentation: http://127.0.0.1:8765/api/docs.
- If 8765 is occupied, use `start-demo.ps1 -Public -Port 18080`; the tunnel points to that port automatically.
- `stop-demo.ps1` stops only its recorded server/tunnel processes; it leaves the database running.
- To stop the dedicated database after stopping the demo, run `& 'C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe' -D F:\Vision_Guard\runtime\postgres-data -w stop`.
- Email is disabled until you supply valid SMTP credentials. Real email delivery is not verified.

## Reproducing the runtime

Use Windows x64 and Python 3.12. `requirements-windows-cpu.txt` records the exact installed package versions, including CPU-only PyTorch. Install it into a fresh virtual environment:

```powershell
python -m venv F:\Vision_Guard\runtime\venv
F:\Vision_Guard\runtime\venv\Scripts\python.exe -m pip install -r F:\Vision_Guard\VisionGuard_FYP\deployment\requirements-windows-cpu.txt
```

The installed `SQLAlchemy==2.0.23` is compatible with this app and loads on this machine; the first unconstrained install selected 2.1.10, whose native extension Windows Application Control blocked. No Windows security settings were changed. A fresh installation also needs PostgreSQL initialized, a configured `backend/.env`, frontend `npm ci` and build, and the official signed `cloudflared.exe` at `runtime/tools/cloudflared.exe`.

## Optional separate frontend hosting

`frontend/vercel.json` prepares the original React app for static hosting and React Router navigation. For a separate hosted frontend, override the demo's `/api` setting with the public HTTPS backend origin at build time. Configure the backend's exact `VISIONGUARD_CORS_ORIGINS` and `FRONTEND_URL`, then restart it.

The Vercel build command preserves existing lint warnings as warnings, matching the verified local production build. Hosting that frontend separately is unnecessary for this temporary presentation setup and does not move camera processing to the cloud.

## If the public link shows Error 1033

This means Cloudflare cannot currently find a connected tunnel, even when its local process still exists. Check the local app at http://127.0.0.1:8765 first. The tunnel launcher now uses explicit IPv4 after observed IPv6 routing failures, and checks public API health before reporting readiness.

If localhost works, reconnect only the public tunnel with:

```powershell
powershell -ExecutionPolicy Bypass -File F:\Vision_Guard\VisionGuard_FYP\deployment\reconnect-tunnel.ps1
```

The reconnect command preserves the application/database, tests a replacement link twice, then switches to it and stops the old tunnel. The new URL is saved in `runtime/demo-url.txt`. If the replacement cannot pass its checks, the existing tunnel is preserved. Recent reconnect logs are `runtime/tunnel-reconnect-*.log`. A temporary tunnel can still disconnect; keep the local URL ready for the presentation.
