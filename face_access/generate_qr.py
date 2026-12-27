import os

import qrcode
from dotenv import load_dotenv

load_dotenv()

QR_SECRET = os.environ["QR_SECRET"]

img = qrcode.make(QR_SECRET)

img.save("vigilon_access_qr.png")

print("QR Code generated successfully!")
print("Saved as: vigilon_access_qr.png")
