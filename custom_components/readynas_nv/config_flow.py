from ipaddress import IPv4Address
import aiohttp
import voluptuous as vol
from homeassistant import config_entries
from . import DOMAIN, fetch

class ReadyNASFlow(config_entries.ConfigFlow, domain=DOMAIN):
    VERSION = 1

    async def async_step_user(self, user_input=None):
        errors = {}
        if user_input is not None:
            try:
                host = IPv4Address(user_input["host"].strip())
                pin = user_input["fingerprint"].replace(":", "").strip().lower()
                if not host.is_private or host.is_loopback or host.is_unspecified or len(bytes.fromhex(pin)) != 32:
                    raise ValueError
                data = {"host":str(host), "fingerprint":pin}
                await self.async_set_unique_id(str(host))
                self._abort_if_unique_id_configured()
                await fetch(self.hass, data)
            except aiohttp.ServerFingerprintMismatch:
                errors["base"] = "pin_mismatch"
            except (aiohttp.ClientError, TimeoutError, OSError):
                errors["base"] = "cannot_connect"
            except ValueError:
                errors["base"] = "invalid_data"
            else:
                return self.async_create_entry(title=f"ReadyNAS {host}",data=data)
        return self.async_show_form(step_id="user", data_schema=vol.Schema({
            vol.Required("host"):str,
            vol.Required("fingerprint"):str,
        }),errors=errors)
