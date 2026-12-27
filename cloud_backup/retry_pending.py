import os
import json
from upload import upload_encrypted_file
from log_event import log_event

PENDING_DIR = "pending_uploads"

def retry_all():
    if not os.path.isdir(PENDING_DIR):
        return

    files = [f for f in os.listdir(PENDING_DIR) if not f.endswith(".json")]
    if not files:
        return

    for fname in files:
        local_path = os.path.join(PENDING_DIR, fname)
        meta_path = local_path + ".json"
        meta = {}
        if os.path.exists(meta_path):
            with open(meta_path) as meta_file:
                meta = json.load(meta_file)

        try:
            remote_path = upload_encrypted_file(local_path)
            log_event(
                user_name=meta.get("user_name", "unknown"),
                entry_method=meta.get("entry_method", "recovered_after_outage"),
                event_type=meta.get("event_type", "entry"),
                is_suspicious=meta.get("is_suspicious", False),
                photo_path=remote_path,
            )
            os.remove(local_path)
            if os.path.exists(meta_path):
                os.remove(meta_path)
            print(f"Recovered and uploaded: {fname}")
        except Exception as e:
            print(f"Still failing for {fname}: {e}")

if __name__ == "__main__":
    retry_all()