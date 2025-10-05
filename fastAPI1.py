# file: system_status_api.py
from fastapi import FastAPI
import uvicorn
import json
import subprocess

app = FastAPI()

@app.get("/status")
def get_status():
    # Jalankan system_status_linux.py
    result = subprocess.run(["python3", "system_status_linux.py"], capture_output=True, text=True)
    if result.returncode == 0:
        return json.loads(result.stdout)
    else:
        return {"error": result.stderr}

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
