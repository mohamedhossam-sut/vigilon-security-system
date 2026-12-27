import cv2
import insightface
import numpy as np
import pickle
import time
import os
import requests

from dotenv import load_dotenv

from pyzbar.pyzbar import decode

import firebase_admin
from firebase_admin import credentials, firestore


# ==========================================
# CLOUD BACKUP (Supabase bridge)
# ==========================================

load_dotenv()

BRIDGE_URL = "http://127.0.0.1:5050/upload"

BRIDGE_API_KEY = os.environ["API_SECRET"]


def send_to_cloud(
    frame,
    user_name,
    method,
    event_type="entry",
    suspicious=False
):

    try:

        ok, buf = cv2.imencode(".jpg", frame)

        if not ok:
            return

        files = {
            "image": (
                "capture.jpg",
                buf.tobytes(),
                "image/jpeg"
            )
        }

        data = {
            "user_name": user_name,
            "method": method,
            "event_type": event_type,
            "suspicious": str(suspicious).lower(),
        }

        headers = {
            "X-API-Key": BRIDGE_API_KEY
        }

        requests.post(
            BRIDGE_URL,
            data=data,
            files=files,
            headers=headers,
            timeout=5
        )

    except Exception as e:

        print("Cloud upload failed:", e)


# ==========================================
# LAPTOP CAMERA
# ==========================================

def save_to_camera_sd():

    # MacBook camera is being used.
    # No ESP32-CAM SD card is available.
    return


# ==========================================
# VIGILON ACCESS SYSTEM
# FACE OR QR
# MACBOOK CAMERA + FIRESTORE
# ==========================================


# ==========================================
# ACCESS SETTINGS
# ==========================================

AUTHORIZED_QR = os.environ["QR_SECRET"]

FACE_THRESHOLD = 0.70

MOVEMENT_THRESHOLD = 15

REQUIRED_MOVEMENTS = 8

RESULT_DISPLAY_TIME = 3

# Prevent repeated denied-event spam
DENIED_EVENT_COOLDOWN = 3


# ==========================================
# MACBOOK CAMERA SETTINGS
# ==========================================

CAMERA_INDEX = 0


# ==========================================
# FIREBASE SERVICE ACCOUNT
# ==========================================

SERVICE_ACCOUNT_FILE = "serviceAccountKey.json"


# ==========================================
# START
# ==========================================

print("================================")
print("       VIGILON ACCESS SYSTEM")
print("================================")
print()

print("Camera source:")
print("MacBook built-in camera")
print()


# ==========================================
# FIREBASE INITIALIZATION
# ==========================================

print("Connecting to Firebase...")

try:

    cred = credentials.Certificate(
        SERVICE_ACCOUNT_FILE
    )

    firebase_admin.initialize_app(cred)

    db = firestore.client()

    print("Firebase connected successfully.")
    print()

except Exception as e:

    print("================================")
    print("ERROR: Firebase initialization failed.")
    print("================================")

    print(e)

    print()

    exit()


# ==========================================
# LOAD FACE AI
# ==========================================

print("Loading Face AI model...")

try:

    app = insightface.app.FaceAnalysis(
        name="buffalo_s",
        providers=[
            "CPUExecutionProvider"
        ]
    )

    app.prepare(
        ctx_id=0,
        det_size=(640, 640)
    )

    print("Face AI model loaded.")
    print()

except Exception as e:

    print("================================")
    print("ERROR: Could not load Face AI.")
    print("================================")

    print(e)

    print()

    exit()


# ==========================================
# LOAD AUTHORIZED FACE
# ==========================================

try:

    with open(
        "known_faces/mohamed.pkl",
        "rb"
    ) as f:

        face_data = pickle.load(f)


    print(
        "Loaded face data type:",
        type(face_data)
    )


    if isinstance(face_data, dict):

        print(
            "Face data keys:",
            face_data.keys()
        )


        if "embedding" in face_data:

            authorized_embedding = (
                face_data["embedding"]
            )


        elif "face_embedding" in face_data:

            authorized_embedding = (
                face_data["face_embedding"]
            )


        else:

            authorized_embedding = None


            for key, value in face_data.items():

                if isinstance(
                    value,
                    (list, tuple, np.ndarray)
                ):

                    if len(value) > 0:

                        authorized_embedding = value

                        break


            if authorized_embedding is None:

                raise ValueError(
                    "Could not find face embedding "
                    "inside mohamed.pkl"
                )


    else:

        authorized_embedding = face_data


    authorized_embedding = np.asarray(
        authorized_embedding,
        dtype=np.float32
    ).flatten()


    if authorized_embedding.size == 0:

        raise ValueError(
            "Authorized face embedding is empty."
        )


    norm = np.linalg.norm(
        authorized_embedding
    )


    if norm == 0:

        raise ValueError(
            "Authorized face embedding has zero norm."
        )


    authorized_embedding = (
        authorized_embedding / norm
    )


    print(
        "Authorized face loaded: mohamed"
    )


    print(
        "Embedding size:",
        authorized_embedding.shape
    )

    print()


except Exception as e:

    print("================================")
    print("ERROR: Could not load authorized face.")
    print("================================")

    print(e)

    print()

    exit()


# ==========================================
# CONNECT TO MACBOOK CAMERA
# ==========================================

print("Connecting to MacBook camera...")
print()


camera = cv2.VideoCapture(
    CAMERA_INDEX
)


# ==========================================
# CAMERA CONFIGURATION
# ==========================================

camera.set(
    cv2.CAP_PROP_FRAME_WIDTH,
    1280
)

camera.set(
    cv2.CAP_PROP_FRAME_HEIGHT,
    720
)


if not camera.isOpened():

    print("================================")
    print("ERROR: Could not open MacBook camera.")
    print("================================")

    print()

    print(
        "Make sure the camera is not being used "
        "by another application."
    )

    print()

    exit()


print(
    "MacBook camera connected successfully."
)

print()


# ==========================================
# GET CAMERA FRAME
# ==========================================

def get_frame():

    ret, frame = camera.read()

    if not ret or frame is None:

        return False, None

    return True, frame


# ==========================================
# READY
# ==========================================

print(
    "Show your FACE or a valid QR code."
)

print(
    "The system will automatically detect which one."
)

print()

print(
    "Press Q to quit."
)

print()


# ==========================================
# VARIABLES
# ==========================================

previous_center = None

movement_count = 0

access_granted = False

access_method = ""

last_result_time = 0

unknown_logged = False

no_face_since = 0

last_denied_event_time = 0


# ==========================================
# FIRESTORE EVENT HELPERS
# ==========================================

def create_event(
    event_type,
    message,
    method=None
):

    data = {

        "type": event_type,

        "message": message,

        "source": "face_ai",

        "timestamp":
            firestore.SERVER_TIMESTAMP,
    }


    if method:

        data["method"] = method

        data["accessMethod"] = method


    try:

        db.collection(
            "events"
        ).add(data)

        print(
            "Event logged:",
            event_type
        )


    except Exception as e:

        print(
            "Could not log event:",
            e
        )


# ==========================================
# DENIED ACCESS
# ==========================================

def log_denied(
    message,
    method
):

    global last_denied_event_time


    now = time.time()


    if (
        now -
        last_denied_event_time
        <
        DENIED_EVENT_COOLDOWN
    ):

        return


    create_event(
        "access_denied",
        message,
        method
    )


    last_denied_event_time = now


# ==========================================
# GRANT ACCESS
# ==========================================

def grant_access(
    method,
    person_name,
    frame_snapshot
):

    global access_granted

    global access_method

    global last_result_time


    print()

    print("==============================")

    print("      ACCESS REQUEST")

    print("==============================")


    method_labels = {

        "face":
            "FACE RECOGNITION",

        "qr":
            "QR CODE",

    }


    print(
        "Method:",
        method_labels.get(
            method,
            method
        )
    )

    print()


    # ======================================
    # FIRESTORE
    # ======================================

    try:

        db.collection(
            "actuators"
        ).document(
            "door"
        ).set(

            {

                "locked":
                    False,

                "accessMethod":
                    method,

                "lastUpdated":
                    firestore.SERVER_TIMESTAMP

            },

            merge=True

        )


        print(
            "Firestore: DOOR UNLOCKED"
        )


        print(
            "ESP32 should open the door."
        )


        print(
            "ESP32 handles the 5-second auto-lock."
        )


        print("==============================")

        print()


        # ==================================
        # CLOUD BACKUP
        # ==================================

        cloud_method = (

            "qr_code"

            if method == "qr"

            else

            "face_recognition"

        )


        send_to_cloud(

            frame_snapshot,

            person_name,

            cloud_method,

            event_type="entry",

            suspicious=False

        )


        # ==================================
        # ESP32 SD SAVE
        # DISABLED FOR MACBOOK CAMERA
        # ==================================

        save_to_camera_sd()


        access_granted = True

        access_method = method

        last_result_time = time.time()


    except Exception as e:

        print("==============================")

        print("      FIREBASE ERROR")

        print("==============================")


        print(e)


        print("==============================")

        print()


        access_granted = False


# ==========================================
# RESET SYSTEM
# ==========================================

def reset_system():

    global previous_center

    global movement_count

    global access_granted

    global access_method

    global last_result_time

    global unknown_logged


    previous_center = None

    movement_count = 0

    access_granted = False

    access_method = ""

    last_result_time = 0

    unknown_logged = False


    print()

    print(
        "System reset."
    )


    print(
        "Waiting for next access attempt..."
    )

    print()


# ==========================================
# MAIN LOOP
# ==========================================

while True:


    # ======================================
    # GET CAMERA FRAME
    # ======================================

    ret, frame = get_frame()


    # ======================================
    # CAMERA ERROR
    # ======================================

    if not ret or frame is None:

        print(
            "ERROR: Could not read MacBook camera frame."
        )

        time.sleep(0.1)

        continue


    # ======================================
    # QR DETECTION
    # ======================================

    qr_codes = decode(frame)

    qr_valid = False

    qr_detected = False


    for qr in qr_codes:


        qr_detected = True


        # ==================================
        # READ QR DATA
        # ==================================

        try:

            qr_text = qr.data.decode(
                "utf-8"
            )

        except Exception:

            qr_text = ""


        # ==================================
        # DRAW QR OUTLINE
        # ==================================

        points = qr.polygon


        if len(points) >= 4:

            pts = np.array(

                [

                    (p.x, p.y)

                    for p in points

                ],

                dtype=np.int32

            )


            cv2.polylines(

                frame,

                [pts],

                True,

                (255, 0, 0),

                3

            )


        # ==================================
        # CHECK QR
        # ==================================

        if qr_text == AUTHORIZED_QR:


            qr_valid = True


            cv2.putText(

                frame,

                "QR VERIFIED",

                (30, 50),

                cv2.FONT_HERSHEY_SIMPLEX,

                1,

                (0, 255, 0),

                2

            )


        else:


            cv2.putText(

                frame,

                "INVALID QR",

                (30, 50),

                cv2.FONT_HERSHEY_SIMPLEX,

                1,

                (0, 0, 255),

                2

            )


    # ======================================
    # INVALID QR EVENT
    # ======================================

    if (

        qr_detected

        and

        not qr_valid

        and

        not access_granted

    ):

        log_denied(

            "Invalid QR code was detected at the access camera",

            "qr"

        )


    # ======================================
    # FACE DETECTION
    # ======================================

    faces = app.get(frame)


    if len(faces) == 0:


        if no_face_since == 0:

            no_face_since = time.time()


        elif (

            time.time()

            -

            no_face_since

            >

            2

        ):

            unknown_logged = False


    else:

        no_face_since = 0


    # ======================================
    # QR ACCESS
    # ======================================

    if (

        qr_valid

        and

        not access_granted

    ):

        grant_access(

            "qr",

            "QR_ACCESS",

            frame

        )


    # ======================================
    # FACE ACCESS
    # ======================================

    if (

        len(faces) > 0

        and

        not access_granted

        and

        not qr_valid

    ):


        # ==================================
        # SELECT LARGEST FACE
        # ==================================

        face = max(

            faces,

            key=lambda f:

            (

                f.bbox[2]

                -

                f.bbox[0]

            )

            *

            (

                f.bbox[3]

                -

                f.bbox[1]

            )

        )


        # ==================================
        # FACE BOX
        # ==================================

        x1, y1, x2, y2 = (

            face.bbox.astype(int)

        )


        # ==================================
        # FACE CENTER
        # ==================================

        center_x = int(

            (x1 + x2) / 2

        )


        center_y = int(

            (y1 + y2) / 2

        )


        # ==================================
        # HEAD MOVEMENT
        # ==================================

        if previous_center is not None:


            distance = np.sqrt(

                (

                    center_x

                    -

                    previous_center[0]

                ) ** 2

                +

                (

                    center_y

                    -

                    previous_center[1]

                ) ** 2

            )


            if (

                distance

                >

                MOVEMENT_THRESHOLD

            ):

                movement_count += 1


        previous_center = (

            center_x,

            center_y

        )


        # ==================================
        # FACE EMBEDDING
        # ==================================

        current_embedding = (

            face.embedding

        )


        current_norm = np.linalg.norm(

            current_embedding

        )


        if current_norm != 0:

            current_embedding = (

                current_embedding

                /

                current_norm

            )


        # ==================================
        # FACE SIMILARITY
        # ==================================

        similarity = float(

            np.dot(

                current_embedding,

                authorized_embedding

            )

        )


        # ==================================
        # IDENTITY
        # ==================================

        if (

            similarity

            >=

            FACE_THRESHOLD

        ):

            identity = "mohamed"

        else:

            identity = "UNKNOWN"


        # ==================================
        # UNKNOWN FACE CLOUD LOG
        # ==================================

        if (

            identity == "UNKNOWN"

            and

            not unknown_logged

        ):


            send_to_cloud(

                frame,

                "unknown",

                "face_recognition",

                event_type="unrecognized_attempt",

                suspicious=True

            )


            save_to_camera_sd()


            unknown_logged = True


        # ==================================
        # LIVENESS
        # ==================================

        if (

            movement_count

            >=

            REQUIRED_MOVEMENTS

        ):

            liveness_text = "LIVE"

        else:

            liveness_text = (

                f"MOVE HEAD "

                f"{movement_count}/"

                f"{REQUIRED_MOVEMENTS}"

            )


        # ==================================
        # COLOR
        # ==================================

        if identity == "mohamed":

            box_color = (

                0,

                255,

                0

            )

        else:

            box_color = (

                0,

                0,

                255

            )


        # ==================================
        # DRAW FACE
        # ==================================

        cv2.rectangle(

            frame,

            (x1, y1),

            (x2, y2),

            box_color,

            2

        )


        # ==================================
        # IDENTITY
        # ==================================

        cv2.putText(

            frame,

            f"Identity: {identity}",

            (

                x1,

                max(

                    y1 - 45,

                    30

                )

            ),

            cv2.FONT_HERSHEY_SIMPLEX,

            0.7,

            box_color,

            2

        )


        # ==================================
        # LIVENESS
        # ==================================

        cv2.putText(

            frame,

            f"Liveness: "

            f"{movement_count}/"

            f"{REQUIRED_MOVEMENTS}",

            (

                x1,

                max(

                    y1 - 15,

                    30

                )

            ),

            cv2.FONT_HERSHEY_SIMPLEX,

            0.7,

            box_color,

            2

        )


        # ==================================
        # SIMILARITY
        # ==================================

        cv2.putText(

            frame,

            f"Similarity: "

            f"{similarity:.3f}",

            (

                x1,

                y2 + 25

            ),

            cv2.FONT_HERSHEY_SIMPLEX,

            0.6,

            box_color,

            2

        )


        # ==================================
        # FACE ACCESS DECISION
        # ==================================

        if (

            movement_count

            >=

            REQUIRED_MOVEMENTS

            and

            identity

            ==

            "mohamed"

        ):

            grant_access(

                "face",

                identity,

                frame

            )


        elif (

            movement_count

            >=

            REQUIRED_MOVEMENTS

            and

            identity

            ==

            "UNKNOWN"

        ):

            log_denied(

                "Face detected but not authorized",

                "face"

            )


    # ======================================
    # WAITING SCREEN
    # ======================================

    if (

        len(faces) == 0

        and

        not qr_detected

        and

        not access_granted

    ):


        cv2.putText(

            frame,

            "SCAN FACE OR QR",

            (30, 50),

            cv2.FONT_HERSHEY_SIMPLEX,

            1,

            (0, 255, 255),

            2

        )


    # ======================================
    # ACCESS GRANTED SCREEN
    # ======================================

    if access_granted:


        cv2.putText(

            frame,

            "ACCESS GRANTED",

            (30, 100),

            cv2.FONT_HERSHEY_SIMPLEX,

            1.2,

            (0, 255, 0),

            3

        )


        cv2.putText(

            frame,

            {

                "face":
                    "FACE RECOGNITION",

                "qr":
                    "QR CODE",

            }.get(

                access_method,

                access_method

            ),

            (30, 140),

            cv2.FONT_HERSHEY_SIMPLEX,

            0.8,

            (0, 255, 0),

            2

        )


        cv2.putText(

            frame,

            "DOOR UNLOCKED",

            (30, 180),

            cv2.FONT_HERSHEY_SIMPLEX,

            0.8,

            (0, 255, 0),

            2

        )


    # ======================================
    # SHOW CAMERA
    # ======================================

    cv2.imshow(

        "VIGILON ACCESS SYSTEM",

        frame

    )


    # ======================================
    # RESET AFTER ACCESS
    # ======================================

    if access_granted:


        if (

            time.time()

            -

            last_result_time

            >=

            RESULT_DISPLAY_TIME

        ):

            reset_system()


    # ======================================
    # QUIT
    # ======================================

    key = cv2.waitKey(1) & 0xFF


    if key == ord("q"):

        break


# ==========================================
# CLEANUP
# ==========================================

try:

    camera.release()

except Exception:

    pass


cv2.destroyAllWindows()


print()

print("================================")

print("       VIGILON STOPPED")

print("================================")