from fastapi import APIRouter
from .visits import router as visits_router

router = APIRouter()
router.include_router(visits_router)

__all__ = ["router"]
