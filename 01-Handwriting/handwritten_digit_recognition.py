"""
Handwritten Digit Recognition
Recognizes digits (0-9) drawn by the user using a trained neural network model
"""

import tkinter as tk
from tkinter import messagebox
import numpy as np
from PIL import Image, ImageDraw
import tensorflow as tf
from tensorflow import keras
import os

# Global variables for canvas drawing
drawing = False
last_x = 0
last_y = 0
canvas_image = None
canvas_draw = None


def initialize_model():
    """
    Load or train the MNIST model for digit recognition
    """
    model_path = 'digit_recognition_model.h5'

    if os.path.exists(model_path):
        print("Loading pre-trained model...")
        model = keras.models.load_model(model_path)
    else:
        print("Training new model on MNIST dataset...")
        # Load and preprocess MNIST dataset
        (x_train, y_train), (x_test, y_test) = keras.datasets.mnist.load_data()

        # Normalize pixel values to [0, 1]
        x_train = x_train.astype('float32') / 255.0
        x_test = x_test.astype('float32') / 255.0

        # Flatten images from 28x28 to 784
        x_train = x_train.reshape(-1, 28 * 28)
        x_test = x_test.reshape(-1, 28 * 28)

        # Convert labels to one-hot encoded format
        y_train = keras.utils.to_categorical(y_train, 10)
        y_test = keras.utils.to_categorical(y_test, 10)

        # Build neural network model
        model = keras.Sequential([
            keras.layers.Dense(128, activation='relu', input_shape=(784,)),
            keras.layers.Dropout(0.2),
            keras.layers.Dense(64, activation='relu'),
            keras.layers.Dropout(0.2),
            keras.layers.Dense(10, activation='softmax')
        ])

        # Compile the model
        model.compile(
            optimizer='adam',
            loss='categorical_crossentropy',
            metrics=['accuracy']
        )

        # Train the model
        print("Training model (this may take a minute)...")
        model.fit(
            x_train, y_train,
            batch_size=128,
            epochs=10,
            validation_data=(x_test, y_test),
            verbose=1
        )

        # Save the trained model
        model.save(model_path)
        print(f"Model saved to {model_path}")

    return model


def preprocess_image(pil_image):
    """
    Preprocess the drawn image to match MNIST format
    """
    # Convert to grayscale
    img = pil_image.convert('L')

    # Resize to 28x28 (MNIST standard)
    img = img.resize((28, 28), Image.Resampling.LANCZOS)

    # Convert to numpy array and normalize
    img_array = np.array(img) / 255.0

    # Flatten to 1D array
    img_array = img_array.reshape(1, -1)

    return img_array


def predict_digit(model, pil_image):
    """
    Predict the digit from the drawn image
    """
    # Preprocess the image
    processed_image = preprocess_image(pil_image)

    # Make prediction
    prediction = model.predict(processed_image, verbose=0)

    # Get the predicted digit and confidence
    predicted_digit = np.argmax(prediction[0])
    confidence = prediction[0][predicted_digit] * 100

    return predicted_digit, confidence


def on_mouse_press(event):
    """Handle mouse press event for drawing"""
    global drawing, last_x, last_y
    drawing = True
    last_x = event.x
    last_y = event.y


def on_mouse_move(event):
    """Handle mouse move event for drawing"""
    global drawing, last_x, last_y
    if drawing:
        # Draw on canvas
        canvas.create_line(
            last_x, last_y, event.x, event.y,
            fill='black', width=5, capstyle=tk.ROUND, smooth=True
        )
        # Draw on PIL image
        canvas_draw.line(
            [(last_x, last_y), (event.x, event.y)],
            fill='black', width=5
        )
        last_x = event.x
        last_y = event.y


def on_mouse_release(event):
    """Handle mouse release event"""
    global drawing
    drawing = False


def clear_canvas():
    """Clear the drawing canvas"""
    global canvas_image, canvas_draw
    canvas.delete("all")
    canvas_image = Image.new('RGB', (280, 280), 'white')
    canvas_draw = ImageDraw.Draw(canvas_image)


def recognize_digit():
    """Recognize the digit drawn on the canvas"""
    try:
        # Make prediction
        digit, confidence = predict_digit(model, canvas_image)

        # Show result
        result_text = f"Recognized Digit: {digit}\nConfidence: {confidence:.2f}%"
        messagebox.showinfo("Recognition Result", result_text)

    except Exception as e:
        messagebox.showerror("Error", f"Error during recognition: {str(e)}")


def main():
    """Initialize and run the GUI application"""
    global canvas, canvas_image, canvas_draw, model

    # Load or train the model
    model = initialize_model()

    # Create GUI window
    root = tk.Tk()
    root.title("Handwritten Digit Recognition")
    root.geometry("400x450")
    root.resizable(False, False)

    # Title label
    title_label = tk.Label(
        root,
        text="Draw a digit (0-9)",
        font=("Arial", 14, "bold")
    )
    title_label.pack(pady=10)

    # Canvas for drawing
    canvas = tk.Canvas(
        root,
        width=280,
        height=280,
        bg='white',
        cursor='pencil'
    )
    canvas.pack(pady=10)

    # Bind mouse events to canvas
    canvas.bind('<Button-1>', on_mouse_press)
    canvas.bind('<B1-Motion>', on_mouse_move)
    canvas.bind('<ButtonRelease-1>', on_mouse_release)

    # Initialize PIL image for processing
    canvas_image = Image.new('RGB', (280, 280), 'white')
    canvas_draw = ImageDraw.Draw(canvas_image)

    # Button frame
    button_frame = tk.Frame(root)
    button_frame.pack(pady=10)

    # Recognize button
    recognize_btn = tk.Button(
        button_frame,
        text="Recognize",
        command=recognize_digit,
        font=("Arial", 12),
        bg='#4CAF50',
        fg='white',
        padx=20,
        pady=10
    )
    recognize_btn.grid(row=0, column=0, padx=5)

    # Clear button
    clear_btn = tk.Button(
        button_frame,
        text="Clear",
        command=clear_canvas,
        font=("Arial", 12),
        bg='#2196F3',
        fg='white',
        padx=20,
        pady=10
    )
    clear_btn.grid(row=0, column=1, padx=5)

    # Instructions label
    instructions = tk.Label(
        root,
        text="1. Draw a digit on the canvas\n2. Click 'Recognize' to identify the digit",
        font=("Arial", 10),
        justify=tk.CENTER
    )
    instructions.pack(pady=10)

    # Start the GUI event loop
    root.mainloop()


if __name__ == "__main__":
    main()
