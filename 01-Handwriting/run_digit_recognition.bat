@echo off
REM Handwritten Digit Recognition - Windows Batch File
REM This script launches the digit recognition GUI application

cd /d "%~dp0"
python handwritten_digit_recognition_sklearn.py
pause
