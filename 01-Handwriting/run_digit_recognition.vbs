' Handwritten Digit Recognition - VBScript Launcher
' This script runs the digit recognition application without showing console window

Set objShell = CreateObject("WScript.Shell")
strPath = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
objShell.Run "python """ & strPath & "\handwritten_digit_recognition_sklearn.py""", 0, False
