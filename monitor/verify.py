"""Check the read-only endpoint using the monitor's public certificate."""
import argparse
import http.client
import ipaddress
import json
import ssl

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("host", type=ipaddress.IPv4Address)
parser.add_argument("certificate", help="Path to the monitor public PEM certificate")
args = parser.parse_args()
context = ssl.create_default_context(cafile=args.certificate)
conn = http.client.HTTPSConnection(str(args.host), 8444, context=context, timeout=12)
try:
    conn.request("GET", "/metrics")
    response = conn.getresponse()
    if response.status != 200:
        raise SystemExit(f"Unexpected HTTP status {response.status}")
    data = json.load(response)
    if data.get("schema") != 1 or not isinstance(data.get("uptime"), int):
        raise SystemExit("Unexpected monitor response")
    print("ReadyNAS monitor OK. Uptime in seconds", data["uptime"])
finally:
    conn.close()
