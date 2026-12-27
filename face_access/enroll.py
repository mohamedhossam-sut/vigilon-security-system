import cv2
import os
import pickle
import insightface

PERSON_NAME = "mohamed"
SAMPLES_NEEDED = 5

SAVE_DIR = "known_faces"
os.makedirs(SAVE_DIR, exist_ok=True)

print("Starting Vigilon Face Enrollment...")

app = insightface.app.FaceAnalysis(
    name="buffalo_s",
    providers=["CPUExecutionProvider"]
)

app.prepare(ctx_id=0, det_size=(640, 640))

camera = cv2.VideoCapture(0)

if not camera.isOpened():
    print("ERROR: Could not open camera.")
    exit()

samples = []

print()
print("Enrollment started.")
print("Look at the camera.")
print("Press SPACE to capture a face sample.")
print("Press Q to cancel.")

while len(samples) < SAMPLES_NEEDED:

    ret, frame = camera.read()

    if not ret:
        print("ERROR: Could not read camera.")
        break

    faces = app.get(frame)

    if len(faces) > 0:

        # Use the largest detected face
        face = max(
            faces,
            key=lambda f: (f.bbox[2] - f.bbox[0]) *
                          (f.bbox[3] - f.bbox[1])
        )

        x1, y1, x2, y2 = map(int, face.bbox)

        cv2.rectangle(
            frame,
            (x1, y1),
            (x2, y2),
            (0, 255, 0),
            2
        )

        cv2.putText(
            frame,
            f"Samples: {len(samples)}/{SAMPLES_NEEDED}",
            (20, 40),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.8,
            (0, 255, 0),
            2
        )

        cv2.putText(
            frame,
            "SPACE = Capture",
            (20, 75),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.7,
            (255, 255, 255),
            2
        )

        if cv2.waitKey(1) & 0xFF == ord(" "):
            samples.append(face.embedding.copy())

            print(
                f"Captured sample "
                f"{len(samples)}/{SAMPLES_NEEDED}"
            )

            cv2.waitKey(300)

    else:

        cv2.putText(
            frame,
            "No face detected",
            (20, 40),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.8,
            (0, 0, 255),
            2
        )

        if cv2.waitKey(1) & 0xFF == ord(" "):
            print("No face detected. Try again.")
            continue

    cv2.imshow("Vigilon - Face Enrollment", frame)

    if cv2.waitKey(1) & 0xFF == ord("q"):
        break

camera.release()
cv2.destroyAllWindows()

if len(samples) == SAMPLES_NEEDED:

    # Average the embeddings
    embedding = sum(samples) / len(samples)

    # Normalize the final embedding
    norm = (embedding ** 2).sum() ** 0.5

    if norm > 0:
        embedding = embedding / norm

    file_path = os.path.join(
        SAVE_DIR,
        f"{PERSON_NAME}.pkl"
    )

    with open(file_path, "wb") as f:
        pickle.dump(
            {
                "name": PERSON_NAME,
                "embedding": embedding
            },
            f
        )

    print()
    print("================================")
    print("Enrollment completed successfully!")
    print(f"Person: {PERSON_NAME}")
    print(f"Saved: {file_path}")
    print("================================")

else:
    print()
    print("Enrollment cancelled.")