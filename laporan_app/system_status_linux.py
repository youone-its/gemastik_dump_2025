#!/usr/bin/env python3
import json
import requests
import psutil
import subprocess

def get_geolocation():
    """Ambil lokasi (lat, lon) berdasarkan IP public."""
    try:
        r = requests.get("http://ip-api.com/json", timeout=5)
        if r.status_code == 200:
            data = r.json()
            return {
                "latitude": data.get("lat", 0.0),
                "longitude": data.get("lon", 0.0),
                "city": data.get("city", "Unknown"),
                "country": data.get("country", "Unknown"),
            }
    except Exception as e:
        return {"latitude": 0.0, "longitude": 0.0, "error": str(e)}
    return {"latitude": 0.0, "longitude": 0.0}


def get_battery_status():
    """Ambil status baterai (kalau ada)."""
    try:
        battery = psutil.sensors_battery()
        if battery:
            return {
                "battery_percent": battery.percent,
                "charging": battery.power_plugged
            }
    except Exception:
        pass
    return {"battery_percent": None, "charging": None}


def get_wifi_status():
    """Cek status WiFi (Linux via nmcli)."""
    try:
        result = subprocess.run(["nmcli", "-t", "-f", "WIFI", "g"], capture_output=True, text=True)
        wifi_status = result.stdout.strip()
        return {"wifi": wifi_status == "enabled"}
    except Exception:
        return {"wifi": None}


def get_bluetooth_status():
    """Cek status Bluetooth (Linux via rfkill)."""
    try:
        result = subprocess.run(["rfkill", "list", "bluetooth"], capture_output=True, text=True)
        if "Soft blocked: no" in result.stdout:
            return {"bluetooth": True}
    except Exception:
        pass
    return {"bluetooth": False}


if __name__ == "__main__":
    geo = get_geolocation()
    battery = get_battery_status()
    wifi = get_wifi_status()
    bt = get_bluetooth_status()

    data = {
        **geo,
        **battery,
        **wifi,
        **bt
    }

    print(json.dumps(data))
