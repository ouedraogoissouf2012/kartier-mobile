@echo off
subst K: /D >nul 2>&1
subst K: "%~dp0"
K:
flutter run %*
subst K: /D >nul 2>&1
