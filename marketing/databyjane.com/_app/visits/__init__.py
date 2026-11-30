from fastapi import APIRouter
from .routes import router as routes_router

# Prefix on the include (as marketing/_app does for /leads) so the route is
# /visits with no trailing slash: sendBeacon would not follow a redirect.
router = APIRouter(tags=["databyjane.com-visits"])
router.include_router(routes_router, prefix="/visits")

__all__ = ["router"]
