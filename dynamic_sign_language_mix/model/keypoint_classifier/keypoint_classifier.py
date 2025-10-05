#!/usr/bin/env python
# -*- coding: utf-8 -*-
import numpy as np
import tensorflow as tf


class KeyPointClassifier(object):
    def __init__(
        self,
        model_path='model/keypoint_classifier/keypoint_classifier.tflite',
        num_threads=1,
    ):
        self.interpreter = tf.lite.Interpreter(model_path=model_path,
                                               num_threads=num_threads)

        self.interpreter.allocate_tensors()
        self.input_details = self.interpreter.get_input_details()
        self.output_details = self.interpreter.get_output_details()

    def pre_process(self, landmark_list):
        # Jika input datar (flattened), ubah ke pasangan
        if isinstance(landmark_list[0], float):
            landmark_list = [landmark_list[i:i+2] for i in range(0, len(landmark_list), 2)]

        # Normalisasi berdasarkan titik tengah tangan
        base_x, base_y = landmark_list[0][0], landmark_list[0][1]
        relative_landmarks = [[x - base_x, y - base_y] for x, y in landmark_list]

        # Flatten dan normalisasi ke [-1, 1]
        flattened = sum(relative_landmarks, [])
        max_value = max(max(map(abs, flattened)), 1e-5)
        normalized = [val / max_value for val in flattened]

        return normalized

    def __call__(
        self,
        landmark_list,
    ):
        input_details_tensor_index = self.input_details[0]['index']
        self.interpreter.set_tensor(
            input_details_tensor_index,
            np.array([landmark_list], dtype=np.float32))
        self.interpreter.invoke()

        output_details_tensor_index = self.output_details[0]['index']

        result = self.interpreter.get_tensor(output_details_tensor_index)

        result_index = np.argmax(np.squeeze(result))

        return result_index
