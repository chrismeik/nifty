# <product id="3f7497f0-8a0f-4e70-89df-c537cf095e87">
"""POST /databyjane.com/visits: one row in jane.analytics per page view from a lead link.

Visits with no valid lead_id (a plain databyjane.com visit) are dropped.

The page sends it with navigator.sendBeacon, so the response body is never read.
Each row is also written as parquet under _data/_postgres/nifty/jane/analytics/ (the
`-- @seed: jane.analytics append` source for a rebuilt database) and copied to S3.
"""
import ipaddress
import logging
import re
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal

import pandas as pd
from fastapi import APIRouter, BackgroundTasks, Request, Response
from pydantic import BaseModel
from sqlalchemy import text

from _app._postgres import engine

log = logging.getLogger(__name__)

router = APIRouter()

_DATA_DIR = Path(__file__).resolve().parents[2] / "_data" / "_postgres" / "nifty" / "jane" / "analytics"
_LEAD_ID = re.compile(r"^[a-z0-9]{1,16}$")
_RATE_WINDOW_SEC = 60
_RATE_MAX_HITS = 30


class VisitRequest(BaseModel):
    lead_id: str | None = None
    event: Literal["view", "contact_click"] = "view"
    path: str | None = None
    referrer: str | None = None
    visitor_id: uuid.UUID | None = None


def _clean_lead_id(value: str | None) -> str | None:
    if not value:
        return None
    value = value.strip().lower()
    return value if _LEAD_ID.match(value) else None


def _client_ip(request: Request) -> str | None:
    raw = request.headers.get("x-real-ip") or (request.client.host if request.client else None)
    try:
        return str(ipaddress.ip_address(raw)) if raw else None
    except ValueError:
        return None


def _cut(value: str | None, length: int) -> str | None:
    return value[:length] if value else None


async def _allowed(ip: str | None) -> bool:
    """30 hits per IP per minute. If Redis is down, let the visit through."""
    if not ip:
        return True
    try:
        from _app._fastapi.rate_limit import allow
        ok, _ = await allow(f"databyjane-visits:{ip}", _RATE_WINDOW_SEC, _RATE_MAX_HITS)
        return ok
    except Exception:
        log.exception("rate limit check failed; allowing visit")
        return True


def _save_parquet(row: dict) -> None:
    """Write one visit as parquet and copy it to S3 (a no-op unless S3_COPY_ENABLED)."""
    try:
        created_at: datetime = row["created_at"]
        folder = _DATA_DIR / f"date={created_at.date().isoformat()}"
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / f"{row['id']}.parquet"
        pd.DataFrame([row]).to_parquet(path, index=False)
    except Exception:
        log.exception("visit parquet write failed for %s", row.get("id"))
        return
    try:
        from _root._ops._dataops._s3_copy import copy_to_s3
        copy_to_s3(path)
    except Exception:
        log.exception("visit s3 copy failed for %s", path)


@router.post("", status_code=204)
async def record_visit(body: VisitRequest, request: Request, background_tasks: BackgroundTasks) -> Response:
    lead_id = _clean_lead_id(body.lead_id)
    if lead_id is None:
        return Response(status_code=204)  # only visits from a lead's link are logged

    ip = _client_ip(request)
    if not await _allowed(ip):
        return Response(status_code=204)

    params = {
        "id":         uuid.uuid4(),
        "lead_id":    lead_id,
        "event":      body.event,
        "path":       _cut(body.path, 255) or "/",
        "referrer":   _cut(body.referrer, 512),
        "user_agent": _cut(request.headers.get("user-agent"), 512),
        "ip_address": ip,
        "visitor_id": body.visitor_id,
        "created_at": datetime.now(timezone.utc),
    }
    async with engine.begin() as conn:
        await conn.execute(
            text("""
                INSERT INTO jane.analytics
                    (id, lead_id, event, path, referrer, user_agent, ip_address, visitor_id, created_at)
                VALUES
                    (:id, :lead_id, :event, :path, :referrer, :user_agent, CAST(:ip_address AS INET), :visitor_id, :created_at)
            """),
            params,
        )

    row = {k: (str(v) if isinstance(v, uuid.UUID) else v) for k, v in params.items()}
    background_tasks.add_task(_save_parquet, row)
    log.info("visit recorded: lead_id=%s path=%s", params["lead_id"], params["path"])
    return Response(status_code=204)
# </product>
