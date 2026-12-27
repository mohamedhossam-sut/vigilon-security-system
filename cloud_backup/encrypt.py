import os
from dotenv import load_dotenv
from cryptography.fernet import Fernet

load_dotenv()
fernet = Fernet(os.getenv("ENCRYPTION_KEY").encode())

def encrypt_file(input_path, output_path=None):
    output_path = output_path or input_path + ".enc"
    with open(input_path, "rb") as f:
        data = f.read()
    with open(output_path, "wb") as f:
        f.write(fernet.encrypt(data))
    return output_path

def decrypt_file(input_path, output_path=None):
    output_path = output_path or input_path.replace(".enc", ".dec")
    with open(input_path, "rb") as f:
        data = f.read()
    with open(output_path, "wb") as f:
        f.write(fernet.decrypt(data))
    return output_path

if __name__ == "__main__":
    out = encrypt_file("test_clip.mp4")
    print("Encrypted file created:", out)