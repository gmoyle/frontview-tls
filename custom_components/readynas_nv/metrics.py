"""Calculate rates only from consecutive samples from the same boot."""
def calculate(current, previous):
    values = dict(current)
    if 0 <= current.get("health_time", -1) <= current["uptime"]:
        values["health_age"] = current["uptime"] - current["health_time"]
    values["load"] = current["load100"] / 100
    values["uptime"] = round(current["uptime"] / 3600, 2)
    if all(k in current for k in ("MemTotal", "MemFree", "Cached", "Buffers")):
        values["memory"] = round((current["MemTotal"] - current["MemFree"] -
                                  current["Buffers"] - current["Cached"]) / 1024, 1)
    if "SwapTotal" in current and "SwapFree" in current:
        values["swap"] = round((current["SwapTotal"] - current["SwapFree"]) / 1024, 1)
    for name in ("capacity", "used", "available", "music_bytes"):
        if name in current:
            values[name] = round(current[name] / 2**30, 2)
    if current.get("capacity") and "used" in current:
        values["usage"] = round(100 * current["used"] / current["capacity"], 1)
    if values.get("health_age", 999999) > 900:
        for name in list(values):
            if name.startswith("disk") or name in ("volume_ok","redundant","fan","temperature"):
                del values[name]
    for name in list(values):
        if name.endswith("_ok"):
            values[name] = "OK" if values[name] else "Check FrontView"
    if "redundant" in values:
        values["redundant"] = "Redundant" if values["redundant"] else "Check FrontView"
    if not previous:
        return values
    seconds = current["uptime"] - previous["uptime"]
    if seconds <= 0:
        return values
    ticks = current["total"] - previous["total"]
    for name, dest in (("busy","cpu"), ("wait","iowait")):
        diff = current[name] - previous[name]
        if ticks > 0 and 0 <= diff <= ticks:
            values[dest] = round(diff * 100 / ticks, 1)
    for name in ("rx","tx"):
        if name in current and name in previous and current[name] >= previous[name]:
            values[name + "_rate"] = round((current[name] - previous[name]) / seconds / 1024, 2)
    return values
