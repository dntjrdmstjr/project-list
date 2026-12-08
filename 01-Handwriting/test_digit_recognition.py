"""
Test script for the digit recognition model
Demonstrates the model's capability on sample test data
"""

from sklearn.datasets import load_digits
from sklearn.model_selection import train_test_split
import joblib
import numpy as np

# Load the trained model and scaler
model = joblib.load('digit_recognition_model.pkl')
scaler = joblib.load('digit_scaler.pkl')

# Load test data
digits = load_digits()
X_test = digits.data
y_test = digits.target

# Split data to get a test set
_, X_test, _, y_test = train_test_split(
    X_test, y_test, test_size=0.2, random_state=42
)

# Scale the test data
X_test_scaled = scaler.transform(X_test)

# Make predictions on first 10 samples
print("=" * 50)
print("Handwritten Digit Recognition - Model Test")
print("=" * 50)
print()

correct = 0
for i in range(10):
    prediction = model.predict([X_test_scaled[i]])[0]
    probability = model.predict_proba([X_test_scaled[i]])[0]
    confidence = probability[prediction] * 100
    actual = y_test[i]

    is_correct = "✓ CORRECT" if prediction == actual else "✗ WRONG"

    print(f"Sample {i + 1}:")
    print(f"  Actual digit: {actual}")
    print(f"  Predicted digit: {prediction}")
    print(f"  Confidence: {confidence:.2f}%")
    print(f"  Result: {is_correct}")
    print()

    if prediction == actual:
        correct += 1

# Calculate accuracy on test samples
print("=" * 50)
print(f"Test Accuracy on 10 samples: {correct}/10 ({correct * 10}%)")
print("=" * 50)
print()

# Overall accuracy
overall_accuracy = model.score(X_test_scaled, y_test) * 100
print(f"Overall Model Accuracy: {overall_accuracy:.2f}%")
print()
print("To use the interactive GUI, run:")
print("  python handwritten_digit_recognition_sklearn.py")
