from flask import Flask, request, render_template, redirect, url_for, session
from werkzeug.security import generate_password_hash, check_password_hash
import sqlite3
import os
import signal
import sys
import mysql.connector

app = Flask(__name__)
app.secret_key = "hogwarts-secret-key"

DB_PATH = os.getenv("DB_PATH", "/data/users.db")

# ---------- DATABASE ----------

def get_db():
    return sqlite3.connect(DB_PATH)

def init_db():
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            first_name TEXT NOT NULL,
            last_name TEXT NOT NULL,
            username TEXT UNIQUE NOT NULL,
            password TEXT NOT NULL,
            animal TEXT NOT NULL,
            house TEXT NOT NULL,
            views_on_magic TEXT NOT NULL
        )
    """)
    conn.commit()
    conn.close()

init_db()
# ---------- HEALTH ----------

@app.route("/health")
def health():
    return "OK", 200

@app.route("/ready")
def ready():
    try:
        conn = get_db()
        conn.execute("SELECT 1")
        conn.close()
        return "READY", 200
    except Exception:
        return "NOT READY", 500

# ---------- ROUTES ----------

@app.route("/")
def home():
    return render_template("home.html")


# ---------- SHUTDOWN ----------

def shutdown_handler(sig, frame):
    sys.exit(0)

signal.signal(signal.SIGTERM, shutdown_handler)
