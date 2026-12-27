import os
from datetime import datetime
from dotenv import load_dotenv
from supabase import create_client

load_dotenv()
supabase = create_client(os.getenv("SUPABASE_URL"), os.getenv("SUPABASE_KEY"))
BUCKET_NAME = "videos"

def upload_encrypted_file(local_path, remote_folder=""):
    filename = os.path.basename(local_path)
    remote_path = f"{remote_folder}{datetime.utcnow().strftime('%Y%m%d_%H%M%S')}_{filename}"
    with open(local_path, "rb") as f:
        supabase.storage.from_(BUCKET_NAME).upload(remote_path, f)
    return remote_path

if __name__ == "__main__":
    from encrypt import encrypt_file
    enc_path = encrypt_file("test_clip.mp4")
    remote = upload_encrypted_file(enc_path)
    print("Uploaded to Supabase as:", remote)
    