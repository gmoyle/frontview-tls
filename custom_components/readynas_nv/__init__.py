"""Read-only local monitoring for the original ReadyNAS NV+."""
import logging
from datetime import timedelta
from ipaddress import IPv4Address
import aiohttp
from homeassistant.helpers.aiohttp_client import async_get_clientsession
from homeassistant.helpers.update_coordinator import DataUpdateCoordinator, UpdateFailed
from .metrics import calculate

DOMAIN = "readynas_nv"
LOGGER = logging.getLogger(__name__)

async def fetch(hass, data):
    host = IPv4Address(data["host"])
    pin = aiohttp.Fingerprint(bytes.fromhex(data["fingerprint"]))
    async with async_get_clientsession(hass).get(
        f"https://{host}:8444/metrics", ssl=pin, allow_redirects=False,
        timeout=aiohttp.ClientTimeout(total=12)
    ) as response:
        response.raise_for_status()
        result = await response.json()
    if not isinstance(result, dict) or result.get("schema") != 1 or not all(
        isinstance(result.get(k), int) for k in ("uptime","total","busy","wait","load100")
    ):
        raise ValueError("Unexpected ReadyNAS metrics")
    return result

async def async_setup_entry(hass, entry):
    previous = None

    async def refresh():
        nonlocal previous
        try:
            raw = await fetch(hass, entry.data)
            values = calculate(raw, previous)
        except (aiohttp.ClientError, TimeoutError, ValueError, OSError) as err:
            previous = None
            raise UpdateFailed(f"ReadyNAS polling failed: {err}") from err
        previous = raw
        return values

    coordinator = DataUpdateCoordinator(
        hass, LOGGER, name=DOMAIN, config_entry=entry,
        update_interval=timedelta(seconds=60), update_method=refresh
    )
    await coordinator.async_config_entry_first_refresh()
    entry.runtime_data = coordinator
    await hass.config_entries.async_forward_entry_setups(entry, ["sensor"])
    return True

async def async_unload_entry(hass, entry):
    return await hass.config_entries.async_unload_platforms(entry, ["sensor"])
