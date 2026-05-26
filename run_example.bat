@echo off
title Personal RAG Launcher

echo Starting Personal RAG...

start "Ollama" cmd /k "ollama run qwen3:8b"

timeout /t 5 /nobreak > nul

start "Backend" cmd /k "cd backend && call .venv\Scripts\activate.bat && uvicorn main:app"

timeout /t 5 /nobreak > nul

start "Frontend" cmd /k "cd frontend && flutter run -d chrome"

echo Done.
pause