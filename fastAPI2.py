# file: system_status_api.py
from fastapi import FastAPI
import uvicorn
import json
import subprocess
import requests

app = FastAPI()

def get_location():
    try:
        # pakai ip-api.com (free, tanpa API key, tapi akurasinya kira-kira)
        resp = requests.get("http://ip-api.com/json/").json()
        return {
            "latitude": resp.get("lat"),
            "longitude": resp.get("lon"),
            "city": resp.get("city"),
            "country": resp.get("country")
        }
    except Exception as e:
        return {
            "latitude": None,
            "longitude": None,
            "error": str(e)
        }

@app.get("/status")
def get_status():
    # Jalankan system_status_linux.py
    result = subprocess.run(["python3", "system_status_linux.py"], capture_output=True, text=True)
    if result.returncode == 0:
        data = json.loads(result.stdout)
        # tambah lokasi
        data.update(get_location())
        return data
    else:
        return {"error": result.stderr}

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
