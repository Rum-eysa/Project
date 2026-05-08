import time
import logging

from fastapi import Request

logger = logging.getLogger(__name__)

async def timing_middleware(request: Request, call_next):
    start = time.time()

    response = await call_next(request)

    ms = (time.time() - start) * 1000

    logger.info(
        f"{request.method} {request.url.path} -> "
        f"{response.status_code} ({ms:.1f}ms)"
    )

    return response