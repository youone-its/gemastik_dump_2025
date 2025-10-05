# file: system_status_api.py
from fastapi import FastAPI
import uvicorn
import json
import subprocess
import requests
import os
from fastapi.responses import StreamingResponse
import cv2
import io

app = FastAPI()

# Simpan API key OpenWeather di environment variable biar aman
OPENWEATHER_API_KEY = os.getenv("OPENWEATHER_API_KEY", "3514366e06dbf1c9ce05f9d5e040470f")

@app.get("/status")
def get_status():
    # Jalankan system_status_linux.py
    result = subprocess.run(["python3", "system_status_linux.py"], capture_output=True, text=True)
    if result.returncode != 0:
        return {"error": result.stderr}

    # Data utama dari system_status_linux.py
    try:
        data = json.loads(result.stdout)
    except json.JSONDecodeError:
        return {"error": "Gagal parse output system_status_linux.py"}

    # Ambil lat/lon dari system_status_linux.py
    lat = data.get("latitude", 0.0)
    lon = data.get("longitude", 0.0)

    # Panggil OpenWeather API untuk tambah data cuaca
    if lat and lon:
        try:
            url = (
                f"http://api.openweathermap.org/data/2.5/weather?"
                f"lat={lat}&lon={lon}&appid={OPENWEATHER_API_KEY}&units=metric"
            )
            r = requests.get(url, timeout=5)
            if r.status_code == 200:
                weather_data = r.json()
                data["temperature"] = weather_data["main"]["temp"]
                data["humidity"] = weather_data["main"]["humidity"]
                data["weather"] = weather_data["weather"][0]["description"]
            else:
                data["temperature"] = None
                data["humidity"] = None
                data["weather"] = "N/A"
        except Exception as e:
            data["temperature"] = None
            data["humidity"] = None
            data["weather"] = f"error: {e}"
    else:
        data["temperature"] = None
        data["humidity"] = None
        data["weather"] = "unknown"

    return data

@app.get("/capture")
def capture_image():
    cap = cv2.VideoCapture(0)   # buka kamera 0
    if not cap.isOpened():
        return {"error": "Tidak bisa akses kamera"}

    ret, frame = cap.read()
    cap.release()

    if not ret:
        return {"error": "Gagal mengambil gambar"}

    # Encode ke JPEG
    _, buffer = cv2.imencode('.jpg', frame)
    io_buf = io.BytesIO(buffer.tobytes())

    return StreamingResponse(io_buf, media_type="image/jpeg", headers={
        "Content-Disposition": "attachment; filename=camera.jpg"
    })

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
