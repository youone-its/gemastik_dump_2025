import os
import numpy as np
from sklearn.preprocessing import LabelEncoder
from tensorflow.keras import layers, models
from glob import glob

DATA_DIR = "data"
MODEL_PATH = "model/gesture_model.h5"
LABEL_PATH = "model/labels.txt"

# Load data
X, y = [], []
for file in glob(f"{DATA_DIR}/*.npy"):
    label = ''.join([c for c in os.path.basename(file) if not c.isdigit()]).replace('.npy', '')
    sequence = np.load(file)  # (30, 1032) karena 30 frame dan 1032 fitur/frame
    if sequence.shape == (30, 1032):  # validasi
        X.append(sequence)
        y.append(label)
    else:
        print(f"❌ Skip {file}, shape: {sequence.shape}")

X = np.array(X)  # shape: (N, 30, 1032)
y = np.array(y)

# Encode label
le = LabelEncoder()
y_encoded = le.fit_transform(y)

# Save label mapping
with open(LABEL_PATH, "w") as f:
    for label in le.classes_:
        f.write(label + "\n")

# Build LSTM model
model = models.Sequential([
    layers.Input(shape=(30, 1032)),  # disesuaikan
    layers.LSTM(256, return_sequences=True),
    layers.LSTM(256),
    layers.Dense(256, activation="relu"),
    layers.Dense(len(le.classes_), activation="softmax")
])

model.compile(optimizer="adam", loss="sparse_categorical_crossentropy", metrics=["accuracy"])
model.summary()

# Train
model.fit(X, y_encoded, epochs=500, batch_size=4)

# Save model
model.save(MODEL_PATH)
print(f"✔️ Model disimpan ke: {MODEL_PATH}")
