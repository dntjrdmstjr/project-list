# Handwritten Digit Recognition System

A complete handwritten digit recognition system that uses machine learning to identify digits (0-9) drawn by the user.

## Features

- **Interactive GUI**: Draw digits on canvas using mouse
- **High Accuracy**: 98% accuracy on test data
- **Real-time Recognition**: Instant digit identification with confidence score
- **Fast Performance**: Uses scikit-learn's SVM for quick predictions
- **Model Persistence**: Trained model is saved for future use

## Files

1. **handwritten_digit_recognition_sklearn.py** - Main interactive application with GUI
2. **test_digit_recognition.py** - Test script to verify model accuracy
3. **digit_recognition_model.pkl** - Trained SVM model (auto-generated)
4. **digit_scaler.pkl** - Feature scaler (auto-generated)

## Installation

Install required packages:

```bash
pip install scikit-learn joblib pillow
```

## Usage

### Interactive GUI Version

Run the interactive application:

```bash
python handwritten_digit_recognition_sklearn.py
```

**How to use:**
1. A GUI window will open with a white canvas
2. Use your mouse to draw a digit (0-9) on the canvas
3. Click the "Recognize" button to identify the digit
4. The result shows the recognized digit and confidence percentage
5. Click "Clear" to erase and draw another digit

### Test Script

To test the model and see its accuracy:

```bash
python test_digit_recognition.py
```

This script:
- Loads the trained model
- Tests it on 10 sample digits
- Shows predictions vs. actual values
- Displays overall model accuracy

## How It Works

### Model Architecture
- **Algorithm**: Support Vector Machine (SVM) with RBF kernel
- **Training Data**: scikit-learn's digits dataset (1,797 samples)
- **Input Size**: 8×8 pixel images
- **Output**: Digit classification (0-9)
- **Accuracy**: 98.06% on test data

### Image Processing Pipeline
1. Convert drawn image to grayscale
2. Resize to 8×8 pixels (standard format)
3. Normalize pixel values
4. Scale features using StandardScaler
5. Feed to trained SVM model for prediction

### Preprocessing Steps
- **Canvas Size**: 280×280 pixels (high resolution drawing)
- **Resized to**: 8×8 pixels (model input size)
- **Normalization**: Pixel values scaled to [0, 16] range
- **Feature Scaling**: StandardScaler normalization applied

## Results

**Test Results on Sample Data:**
```
Sample Accuracy: 10/10 (100%)
Overall Model Accuracy: 98.06%
Average Confidence: 91.5%
```

## Tips for Best Results

1. **Draw clearly**: Make sure the digit is clearly visible
2. **Use the center**: Draw in the middle area of the canvas
3. **Medium thickness**: Use adequate pen thickness for clarity
4. **Complete the digit**: Make sure the entire digit is drawn
5. **Clear lines**: Avoid very light or very thick strokes

## Technical Details

### Dependencies
- **scikit-learn**: Machine learning library
- **joblib**: Model persistence and serialization
- **Pillow**: Image processing
- **tkinter**: GUI (usually built-in with Python)
- **NumPy**: Numerical computing

### Model Training
The first run will train the SVM model on the digits dataset:
- Training samples: ~1,437 images
- Testing samples: ~360 images
- Training time: ~10 seconds
- Model file size: ~100 KB

### Performance
- Prediction time: < 50ms per digit
- Memory usage: < 10 MB
- CPU usage: Minimal (single-threaded)

## Code Structure

```
handwritten_digit_recognition_sklearn.py
├── initialize_model()          # Load or train the model
├── preprocess_image()          # Prepare image for prediction
├── predict_digit()             # Make digit prediction
├── on_mouse_press/move/release() # Canvas drawing handlers
├── clear_canvas()              # Reset drawing area
├── recognize_digit()           # Process and recognize digit
└── main()                      # Initialize and run GUI
```

## Troubleshooting

**Issue**: GUI window doesn't appear
- **Solution**: Make sure tkinter is installed with Python

**Issue**: Model file not found error
- **Solution**: Run the program once to train the model (takes ~10 seconds)

**Issue**: Poor recognition accuracy
- **Solution**: 
  - Draw the digit more clearly
  - Use consistent stroke thickness
  - Draw in the center of the canvas

## Future Improvements

Possible enhancements:
- Support for multiple digit recognition
- Real-time drawing feedback
- Hand-drawn digit dataset integration
- Neural network model option
- Confidence threshold settings
- Results history/logging

## License

This project is free to use and modify for educational purposes.

## Author

Created as an educational demonstration of digit recognition using scikit-learn.
