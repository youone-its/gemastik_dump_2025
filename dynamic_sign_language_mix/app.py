#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import os
import sys
import time
import csv
import numpy as np
import cv2
import mediapipe as mp
from collections import Counter, deque
from tensorflow.keras.models import load_model

# Tambahkan root agar modul di folder model/ bisa diimport
ROOT = os.path.dirname(__file__)
sys.path.append(ROOT)

# —— Impor Pose Classifier —— 
from model.keypoint_classifier.keypoint_classifier import KeyPointClassifier
from model.point_history_classifier.point_history_classifier import PointHistoryClassifier

# —— Simple FPS calculator —— 
class CvFpsCalc:
    def __init__(self, buffer_len=10):
        self._times = deque(maxlen=buffer_len)
    def get(self):
        t = time.time()
        self._times.append(t)
        if len(self._times) >= 2:
            fps = (len(self._times)-1) / (self._times[-1] - self._times[0])
        else:
            fps = 0.0
        return fps

# —— Konstanta Path —— 
GESTURE_MODEL_PATH   = "model/gesture_model.h5"
GESTURE_LABELS_PATH  = "model/labels.txt"
KP_LABEL_CSV         = "model/keypoint_classifier/keypoint_classifier_label.csv"
PH_LABEL_CSV         = "model/point_history_classifier/point_history_classifier_label.csv"
RESULT_FILE          = "result.txt"

# —— Hyperparameter / Threshold —— 
SEQ_LEN         = 30
PRED_INTERVAL   = 10
CONF_THRESH     = 0.95
MOTION_THRESH   = 0.01
POSE_STABLE_SEC = 1.0

# —— Load Gesture Model & Labels —— 
gesture_model = load_model(GESTURE_MODEL_PATH)
with open(GESTURE_LABELS_PATH, "r") as f:
    g_labels = [l.strip() for l in f if l.strip()]

# —— Inisialisasi Pose Classifier —— 
kp_clf = KeyPointClassifier()
ph_clf = PointHistoryClassifier()
with open(KP_LABEL_CSV, encoding="utf-8-sig") as f:
    kp_labels = [row[0] for row in csv.reader(f)]
with open(PH_LABEL_CSV, encoding="utf-8-sig") as f:
    ph_labels = [row[0] for row in csv.reader(f)]

# —— MediaPipe Hands —— 
mp_hands = mp.solutions.hands
hands = mp_hands.Hands(
    static_image_mode=False,
    max_num_hands=2,
    min_detection_confidence=0.7,
    min_tracking_confidence=0.5
)

# —— State Machine & Histories —— 
frame_buf      = []
last_gesture   = "idle"
last_valid_g   = "idle"
last_landmarks = None
last_pose_time = time.time()
last_write     = ""
is_pose_ready  = False
open(RESULT_FILE, "w").close()

history_len = 16
point_history = deque(maxlen=history_len)
finger_history = deque(maxlen=history_len)
fps_calc = CvFpsCalc()

# —— Main Loop —— 
cap = cv2.VideoCapture(0)
print("🔀 Hybrid Gesture↔Pose (q to quit)")

while True:
    ret, img = cap.read()
    if not ret:
        break
    img = cv2.flip(img, 1)
    fps = fps_calc.get()

    rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    results = hands.process(rgb)

    # —— GESTURE FEATURE (108 dim) —— 
    kp108 = [0]*12  # face placeholder
    if results.multi_hand_landmarks:
        for hl in results.multi_hand_landmarks:
            for lm in hl.landmark:
                kp108 += [lm.x, lm.y]
        if len(results.multi_hand_landmarks) == 1:
            kp108 += [0]*42
    else:
        kp108 += [0]*84
    kp108 += [0]*12  # pose ignored

    # —— POSE FEATURE (42 dim) —— 
    if results.multi_hand_landmarks:
        lm_list = results.multi_hand_landmarks[0].landmark
        pre_lm = [coord for lm in lm_list for coord in (lm.x, lm.y)]
    else:
        pre_lm = [0]*42

    # Finger point history
    if results.multi_hand_landmarks:
        pt = lm_list[8]
        point_history.append(
            [int(pt.x*img.shape[1]), int(pt.y*img.shape[0])]
        )
    else:
        point_history.append([0,0])

    # Motion check
    if last_landmarks is not None:
        delta = np.mean(np.abs(np.array(pre_lm) - np.array(last_landmarks)))
    else:
        delta = 0
    last_landmarks = pre_lm
    now = time.time()

    # Switch logic
    stable_pose = (delta < MOTION_THRESH) and (now - last_pose_time >= POSE_STABLE_SEC)
    use_pose    = is_pose_ready and stable_pose

    if use_pose:
        # —— POSE MODE —— 
        landmark_list = [pre_lm[i:i+2] for i in range(0, len(pre_lm), 2)]
        x1 = kp_clf.pre_process(landmark_list)
        hand_sign_id = kp_clf(x1)
        ph_input = ph_clf.pre_process(point_history)
        finger_id = ph_clf(ph_input)
        finger_history.append(finger_id)
        most_common_fg = Counter(finger_history).most_common(1)[0][0]

        label = kp_labels[hand_sign_id]
        if most_common_fg != 0:
            label += f" + {ph_labels[most_common_fg]}"

        if label != last_write:
            with open(RESULT_FILE, "a") as f:
                f.write(label + " ")
            last_write = label
            print("📐 Pose:", label)

        frame_buf.clear()

    else:
        # —— GESTURE MODE —— 
        frame_buf.append(kp108)
        if len(frame_buf) > SEQ_LEN:
            frame_buf.pop(0)

        if len(frame_buf) == SEQ_LEN and len(frame_buf) % PRED_INTERVAL == 0:
            seq = np.expand_dims(frame_buf, 0)
            p = gesture_model.predict(seq)[0]
            idx, conf = np.argmax(p), p.max()
            lbl = g_labels[idx]
            if conf >= CONF_THRESH:
                last_valid_g = lbl
                if lbl.lower() != "idle":
                    is_pose_ready = True  # 💡 aktifkan mode pose

            if last_valid_g.lower() == "idle":
                if last_gesture and last_gesture != last_valid_g:
                    with open(RESULT_FILE, "a") as f:
                        f.write(last_gesture + " ")
                    last_write = last_gesture
                    print("🤖 Gesture:", last_gesture)
                last_pose_time = now
            else:
                last_gesture = last_valid_g

    # —— UI —— 
    if results.multi_hand_landmarks:
        for hl in results.multi_hand_landmarks:
            mp.solutions.drawing_utils.draw_landmarks(
                img, hl, mp_hands.HAND_CONNECTIONS)

    mode_txt = "POSE" if use_pose else "GESTURE"
    cv2.putText(img, f"{mode_txt} | FPS:{int(fps)}",
                (10,30), cv2.FONT_HERSHEY_SIMPLEX, 1, (0,255,0), 2)

    cv2.imshow("Hybrid App", img)
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

cap.release()
cv2.destroyAllWindows()
