"""
Handwritten Digit Recognition using scikit-learn
Recognizes digits (0-9) drawn by the user using a trained SVM model
"""

import tkinter as tk
from tkinter import messagebox
import numpy as np
from PIL import Image, ImageDraw
from sklearn.datasets import load_digits
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.svm import SVC
import joblib
import os
import warnings

warnings.filterwarnings('ignore')

# Global variables for canvas drawing
drawing = False
last_x = 0
last_y = 0
canvas_image = None
canvas_draw = None


def initialize_model():
    """
    Load or train the SVM model for digit recognition
    """
    model_path = 'digit_recognition_model.pkl'
    scaler_path = 'digit_scaler.pkl'

    if os.path.exists(model_path) and os.path.exists(scaler_path):
        print("Loading pre-trained model...")
        model = joblib.load(model_path)
        scaler = joblib.load(scaler_path)
    else:
        print("Training new model on digit dataset...")
        # Load the digit dataset
        digits = load_digits()
        X = digits.data
        y = digits.target

        # Split data into training and testing sets
        X_train, X_test, y_train, y_test = train_test_split(
            X, y, test_size=0.2, random_state=42
        )

        # Create and fit the scaler
        scaler = StandardScaler()
        X_train_scaled = scaler.fit_transform(X_train)
        X_test_scaled = scaler.transform(X_test)

        # Train SVM model
        print("Training Support Vector Machine...")
        model = SVC(kernel='rbf', C=10, gamma='scale', probability=True)
        model.fit(X_train_scaled, y_train)

        # Evaluate the model
        accuracy = model.score(X_test_scaled, y_test)
        print(f"Model accuracy: {accuracy * 100:.2f}%")

        # Save the trained model and scaler
        joblib.dump(model, model_path)
        joblib.dump(scaler, scaler_path)
        print(f"Model saved to {model_path}")
        print(f"Scaler saved to {scaler_path}")

    return model, scaler


def preprocess_image(pil_image):
    """
    Preprocess the drawn image to match digit dataset format (8x8)
    """
    # Convert to grayscale
    img = pil_image.convert('L')

    # Resize to 8x8 (digit dataset standard)
    img = img.resize((8, 8), Image.Resampling.LANCZOS)

    # Convert to numpy array
    img_array = np.array(img)

    # Normalize to [0, 16] range (similar to dataset)
    img_array = (img_array / 255.0) * 16

    # Flatten to 1D array
    img_array = img_array.reshape(1, -1)

    return img_array


def predict_digit(model, scaler, pil_image):
    """
    Predict the digit from the drawn image
    """
    # Preprocess the image
    processed_image = preprocess_image(pil_image)

    # Scale the image
    processed_image = scaler.transform(processed_image)

    # Make prediction
    predicted_digit = model.predict(processed_image)[0]

    # Get confidence (probability)
    probabilities = model.predict_proba(processed_image)[0]
    confidence = probabilities[predicted_digit] * 100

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
        digit, confidence = predict_digit(model, scaler, canvas_image)

        # Show result
        result_text = f"Recognized Digit: {digit}\nConfidence: {confidence:.2f}%"
        messagebox.showinfo("Recognition Result", result_text)

    except Exception as e:
        messagebox.showerror("Error", f"Error during recognition: {str(e)}")


def main():
    """Initialize and run the GUI application"""
    global canvas, canvas_image, canvas_draw, model, scaler

    # Load or train the model
    model, scaler = initialize_model()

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
