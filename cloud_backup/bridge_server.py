from flask import Flask, request
from encrypt import encrypt_file
from upload import upload_encrypted_file
from log_event import log_event
from retry_pending import retry_all
from dotenv import load_dotenv
import os
import json
import threading
import time
from datetime import datetime

load_dotenv()
API_SECRET = os.getenv("API_SECRET")

app = Flask(__name__)
TEMP_DIR = "incoming"
PENDING_DIR = "pending_uploads"
os.makedirs(TEMP_DIR, exist_ok=True)
os.makedirs(PENDING_DIR, exist_ok=True)


def background_retry_loop():
    while True:
        retry_all()
        time.sleep(60)


@app.route("/upload", methods=["POST"])
def receive_capture():
    if request.headers.get("X-API-Key") != API_SECRET:
        return {"error": "unauthorized"}, 401

    user_name = request.form.get("user_name", "unknown")
    entry_method = request.form.get("method", "unknown")
    event_type = request.form.get("event_type", "entry")
    is_suspicious = request.form.get("suspicious", "false").lower() == "true"

    file = request.files.get("image")
    remote_path = None
    photo_status = "no_photo_sent"

    if file:
        ext = os.path.splitext(file.filename or "")[1] or ".jpg"
        filename = f"capture_{datetime.utcnow().strftime('%Y%m%d_%H%M%S%f')}{ext}"
        local_path = os.path.join(TEMP_DIR, filename)
        file.save(local_path)

        enc_path = encrypt_file(local_path)
        os.remove(local_path)

        try:
            remote_path = upload_encrypted_file(enc_path)
            os.remove(enc_path)
            photo_status = "uploaded"
        except Exception as e:
            safe_path = os.path.join(PENDING_DIR, os.path.basename(enc_path))
            os.rename(enc_path, safe_path)
            meta_path = safe_path + ".json"
            with open(meta_path, "w") as meta_file:
                json.dump({
                    "user_name": user_name,
                    "entry_method": entry_method,
                    "event_type": event_type,
                    "is_suspicious": is_suspicious,
                }, meta_file)
            photo_status = "saved_locally_pending_upload"

    log_event(
        user_name=user_name,
        entry_method=entry_method,
        event_type=event_type,
        is_suspicious=is_suspicious,
        photo_path=remote_path,
    )

    return {"status": "ok", "photo_status": photo_status, "stored_as": remote_path}


if __name__ == "__main__":
    threading.Thread(target=background_retry_loop, daemon=True).start()
    app.run(host="0.0.0.0", port=5050, threaded=True)