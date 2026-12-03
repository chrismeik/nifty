from _app._apscheduler.scheduler import start_scheduler, stop_scheduler


async def startup():
    start_scheduler()


async def shutdown():
    stop_scheduler()
