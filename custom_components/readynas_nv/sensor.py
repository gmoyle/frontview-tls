from datetime import datetime, timezone
from homeassistant.components.sensor import SensorEntity, SensorDeviceClass, SensorStateClass
from homeassistant.helpers.update_coordinator import CoordinatorEntity
from homeassistant.helpers.device_registry import DeviceInfo
from . import DOMAIN

FIELDS = [
    ("cpu","CPU busy","%"), ("iowait","CPU I/O wait","%"),
    ("load","One minute load",None), ("uptime","Uptime","h"),
    ("memory","Memory used excluding cache","MiB"), ("swap","Swap used","MiB"),
    ("rx_rate","Network receive","KiB/s"), ("tx_rate","Network transmit","KiB/s"),
    ("capacity","Volume capacity","GiB"), ("available","Volume available","GiB"),
    ("used","Volume used","GiB"), ("usage","Volume usage","%"),
    ("inodes","Allocated inodes","inodes"), ("volume_ok","Volume status",None),
    ("redundant","RAID redundancy",None), ("temperature","Enclosure temperature","°C"),
    ("fan","Fan speed","rpm"), ("health_age","Health sample age","s"),
    ("music_files","Music folder files","files"), ("music_bytes","Music folder size","GiB"),
    ("music_date","Music inventory updated",None), ("music_errors","Music inventory errors","errors"),
]
for n in range(1,5):
    FIELDS.extend([(f"disk{n}_temp",f"Drive {n} temperature","°C"),
                   (f"disk{n}_ok",f"Drive {n} status",None)])

async def async_setup_entry(hass, entry, async_add_entities):
    async_add_entities(ReadyNASMetric(entry, *field) for field in FIELDS)

class ReadyNASMetric(CoordinatorEntity, SensorEntity):
    _attr_has_entity_name = True

    def __init__(self, entry, key, name, unit):
        super().__init__(entry.runtime_data)
        self.key = key
        self._attr_name = name
        self._attr_unique_id = f"{entry.unique_id}_{key}"
        self._attr_device_info = DeviceInfo(
            identifiers={(DOMAIN,entry.unique_id)}, manufacturer="NETGEAR",
            model="ReadyNAS NV+ v1", name="ReadyNAS NV+",
            configuration_url=f"https://{entry.data['host']}:8443/admin/"
        )
        self._attr_native_unit_of_measurement = unit
        if unit or key == "load":
            self._attr_state_class = SensorStateClass.MEASUREMENT
        if unit == "°C":
            self._attr_device_class = SensorDeviceClass.TEMPERATURE
        if key == "music_date":
            self._attr_device_class = SensorDeviceClass.TIMESTAMP

    @property
    def native_value(self):
        value = self.coordinator.data.get(self.key)
        if self.key == "music_date" and value is not None:
            return datetime.fromtimestamp(value,timezone.utc)
        return value
