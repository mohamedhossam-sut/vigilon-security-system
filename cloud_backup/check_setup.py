import os
from dotenv import load_dotenv
from supabase import create_client
from cryptography.fernet import Fernet

load_dotenv()
url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_KEY")
enc_key = os.getenv("ENCRYPTION_KEY")

print("OK: SUPABASE_URL ->", url if url else "FAIL: missing")
print("OK: SUPABASE_KEY present" if key else "FAIL: SUPABASE_KEY missing")

if enc_key:
    try:
        Fernet(enc_key.encode())
        print("OK: ENCRYPTION_KEY is valid")
    except Exception as e:
        print("FAIL: ENCRYPTION_KEY invalid ->", e)
else:
    print("FAIL: ENCRYPTION_KEY missing")

try:
    supabase = create_client(url, key)
    supabase.storage.list_buckets()
    print("OK: Supabase connection succeeded")
except Exception as e:
    print("FAIL: connection failed ->", e)