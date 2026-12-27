import os
from dotenv import load_dotenv
from supabase import create_client

load_dotenv()
supabase = create_client(os.getenv("SUPABASE_URL"), os.getenv("SUPABASE_KEY"))

def log_event(user_name="unknown", entry_method="unknown", event_type="entry", is_suspicious=False, photo_path=None):
    data = {
        "user_name": user_name,
        "entry_method": entry_method,
        "event_type": event_type,
        "is_suspicious": is_suspicious,
        "photo_path": photo_path,
    }
    result = supabase.table("access_logs").insert(data).execute()
    return result