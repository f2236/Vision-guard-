"""Serve the unchanged API and production React build from one origin."""
from contextlib import asynccontextmanager
from pathlib import Path
import sys

from fastapi import FastAPI
from starlette.exceptions import HTTPException
from starlette.staticfiles import StaticFiles

PROJECT_ROOT = Path(__file__).resolve().parents[1]
BUILD_ROOT = PROJECT_ROOT / "frontend" / "build"
if not (BUILD_ROOT / "index.html").is_file():
    raise RuntimeError("Build the frontend with REACT_APP_API_BASE_URL=/api first.")
sys.path.insert(0, str(PROJECT_ROOT / "backend"))
from main import app as api_app  # noqa: E402


class SPAStaticFiles(StaticFiles):
    async def get_response(self, path, scope):
        try:
            return await super().get_response(path, scope)
        except HTTPException as exc:
            # React Router owns extensionless page paths. Missing assets stay 404.
            accept = dict(scope.get("headers", [])).get(b"accept", b"")
            if (exc.status_code == 404 and scope["method"] in ("GET", "HEAD")
                    and b"text/html" in accept and not Path(path).suffix
                    and not path.startswith(("api/", "static/"))):
                return await super().get_response("index.html", scope)
            raise


@asynccontextmanager
async def lifespan(app):
    # Mounted applications do not receive lifespan events automatically.
    async with api_app.router.lifespan_context(api_app):
        yield


app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None, lifespan=lifespan)
app.mount("/api", api_app)
app.mount("/", SPAStaticFiles(directory=str(BUILD_ROOT), html=True))
