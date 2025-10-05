#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import argparse
import copy
import csv
import itertools
from collections import Counter, deque

import cv2 as cv
import mediapipe as mp
import numpy as np

# pastikan Python tahu folder project sebagai module root
import os, sys
ROOT = os.path.dirname(__file__)
if ROOT not in sys.path:
    sys.path.append(ROOT)

# —— Import classifier langsung dari subfoldernya —— 
from model.keypoint_classifier.keypoint_classifier import KeyPointClassifier
from model.point_history_classifier.point_history_classifier import PointHistoryClassifier

# —— Import util dari utils/landmark_utils.py dan utils/cvfpscalc.py —— 
from utils.landmark_utils import (
    calc_bounding_rect,
    calc_landmark_list,
    pre_process_landmark,
    pre_process_point_history,
    logging_csv,
    draw_bounding_rect,
    draw_landmarks,
    draw_info_text,
    draw_point_history,
    draw_info
)
from utils.cvfpscalc import CvFpsCalc


def get_args():
    parser = argparse.ArgumentParser()
    parser.add_argument("--device", type=int, default=0)
    parser.add_argument("--width",  type=int, default=960)
    parser.add_argument("--height", type=int, default=540)
    parser.add_argument(
        "--use_static_image_mode",
        action="store_true",
        help="treat input as static images"
    )
    parser.add_argument(
        "--min_detection_confidence",
        type=float,
        default=0.7
    )
    parser.add_argument(
        "--min_tracking_confidence",
        type=float,
        default=0.5
    )
    return parser.parse_args()


def main():
    args = get_args()

    # Camera setup
    cap = cv.VideoCapture(args.device)
    cap.set(cv.CAP_PROP_FRAME_WIDTH,  args.width)
    cap.set(cv.CAP_PROP_FRAME_HEIGHT, args.height)

    # MediaPipe Hands
    mp_h = mp.solutions.hands
    hands = mp_h.Hands(
        static_image_mode=args.use_static_image_mode,
        max_num_hands=2,
        min_detection_confidence=args.min_detection_confidence,
        min_tracking_confidence=args.min_tracking_confidence,
    )

    # Classifiers
    kp_clf = KeyPointClassifier()
    ph_clf = PointHistoryClassifier()

    # Labels
    with open(
        "model/keypoint_classifier/keypoint_classifier_label.csv",
        encoding="utf-8-sig"
    ) as f:
        kp_labels = [row[0] for row in csv.reader(f)]
    with open(
        "model/point_history_classifier/point_history_classifier_label.csv",
        encoding="utf-8-sig"
    ) as f:
        ph_labels = [row[0] for row in csv.reader(f)]

    # FPS meter
    cvFpsCalc = CvFpsCalc(buffer_len=10)

    # Histories
    history_length = 16
    point_history        = deque(maxlen=history_length)
    finger_gesture_history = deque(maxlen=history_length)

    print("🖐️ Jalankan app_pose.py — tekan ESC untuk keluar")

    while True:
        fps = cvFpsCalc.get()
        key = cv.waitKey(10)
        if key == 27:  # ESC
            break

        ret, frame = cap.read()
        if not ret:
            break
        frame = cv.flip(frame, 1)
        debug_image = copy.deepcopy(frame)

        # process
        img_rgb = cv.cvtColor(frame, cv.COLOR_BGR2RGB)
        results = hands.process(img_rgb)

        if results.multi_hand_landmarks:
            for hand_landmarks, handedness in zip(
                results.multi_hand_landmarks,
                results.multi_handedness
            ):
                # bounding rect & landmarks
                brect = calc_bounding_rect(debug_image, hand_landmarks)
                landmark_list = calc_landmark_list(debug_image, hand_landmarks)

                # preprocess
                pre_lm = pre_process_landmark(landmark_list)
                pre_ph = pre_process_point_history(debug_image, point_history)

                # logging (optional)
                logging_csv(
                    number=-1,
                    mode=0,
                    landmark_list=pre_lm,
                    point_history_list=pre_ph
                )

                # update point history
                hand_id = kp_clf(pre_lm)
                if hand_id == 2:  # point gesture
                    point_history.append(landmark_list[8])
                else:
                    point_history.append([0, 0])

                # finger gesture
                finger_id = 0
                if len(pre_ph) == history_length * 2:
                    finger_id = ph_clf(pre_ph)
                finger_gesture_history.append(finger_id)
                most_common_fg_id = Counter(finger_gesture_history).most_common(1)[0][0]

                # draw
                debug_image = draw_bounding_rect(use_brect=True, image=debug_image, brect=brect)
                debug_image = draw_landmarks(debug_image, landmark_list)
                debug_image = draw_info_text(
                    debug_image,
                    brect,
                    handedness.classification[0].label,
                    kp_labels[hand_id],
                    ph_labels[most_common_fg_id]
                )
        else:
            point_history.append([0, 0])

        # overlays
        debug_image = draw_point_history(debug_image, point_history)
        debug_image = draw_info(debug_image, fps, mode=0, number=-1)

        cv.imshow("Hand Pose Recognition", debug_image)

    cap.release()
    cv.destroyAllWindows()


if __name__ == "__main__":
    main()
