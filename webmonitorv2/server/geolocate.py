#!/usr/bin/env python3
import psutil
import platform
import json
import time
import subprocess
import requests


def get_wifi_status():
    try:
        ssid = subprocess.check_output(["iwgetid", "-r"]).decode().strip()
        bssid = subprocess.check_output(["iwgetid", "-a", "-r"]).decode().strip()
        if ssid:
            return {"connected": True, "ssid": ssid, "bssid": bssid}
        else:
            return {"connected": False, "ssid": None, "bssid": None}
    except Exception:
        return {"connected": False, "ssid": None, "bssid": None}


def get_bluetooth_connections():
    try:
        output = subprocess.check_output(["bluetoothctl", "info"]).decode()
        devices = []
        for line in output.splitlines():
            if line.strip().startswith("Name:"):
                devices.append(line.split("Name:")[1].strip())
        return devices
    except Exception:
        return []


def get_ip_geolocation():
    try:
        res = requests.get("http://ip-api.com/json/").json()
        return {
            "latitude": res.get("lat"),
            "longitude": res.get("lon"),
            "city": res.get("city"),
            "country": res.get("country")
        }
    except Exception:
        return {"latitude": None, "longitude": None, "city": None, "country": None}


def main():
    battery = psutil.sensors_battery()
    mem = psutil.virtual_memory()
    cpu_percent = psutil.cpu_percent(interval=1)
    uptime = time.time() - psutil.boot_time()
    wifi = get_wifi_status()
    bt_devices = get_bluetooth_connections()
    geo = get_ip_geolocation()

    data = {
        "hostname": platform.node(),
        "os": platform.system(),
        "batteryLevel": battery.percent if battery else None,
        "isCharging": battery.power_plugged if battery else None,
        "memoryUsage": round(mem.used / (1024 ** 3), 2),
        "memoryTotal": round(mem.total / (1024 ** 3), 2),
        "cpuUsage": cpu_percent,
        "uptime": int(uptime // 60),
        "wifiConnected": wifi["connected"],
        "wifiSSID": wifi["ssid"],
        "wifiBSSID": wifi["bssid"],
        "bluetoothDevices": bt_devices,
        "location": geo,
        "lastSeen": time.strftime('%Y-%m-%d %H:%M:%S'),
    }

    print(json.dumps(data))


if __name__ == "__main__":
    main()
