import speech_recognition as sr
import subprocess
import sys
import time
import os
import atexit

# --- Configuration ---
MIC_DEVICE_INDEX = None
CLIPBOARD_COMMAND = "wl-copy"

# TIMEOUT SETTING (in seconds)
IDLE_TIMEOUT_SECONDS = 20

# --- File Paths ---
# Define the path for the lock file using the user's runtime directory
RUNTIME_DIR = os.environ.get('XDG_RUNTIME_DIR', '/tmp') 
LOCK_FILE = os.path.join(RUNTIME_DIR, 'voice_daemon_pid.lock')
# --------------------

# --- Initialize Components ---
recognizer = sr.Recognizer()
recognizer.pause_threshold = 1.4
mic = sr.Microphone(device_index=MIC_DEVICE_INDEX)
listening = True
last_activity_time = time.time()

# --- Utility Functions ---

def cleanup_and_exit():
    """Removes the PID lock file on clean or timeout exit."""
    if os.path.exists(LOCK_FILE):
        os.remove(LOCK_FILE)

def send_shutdown_notification():
    """Sends the custom 'OFF' notification matching the shell script."""
    # This notification is sent ONLY when the script times itself out.
    subprocess.run(["notify-send", "Lemon Board", "KUCH COPY NHI HOGA!! 😤"])

# --- Voice Listening Loop ---

def run_stt(source):
    """Listens once, recognizes speech, and copies to clipboard."""
    global listening
    global last_activity_time

    # 1. Check for Idle Timeout
    if time.time() - last_activity_time > IDLE_TIMEOUT_SECONDS:
        # TIMEOUT ACTION: Notify, cleanup lock file, and exit
        send_shutdown_notification() 
        cleanup_and_exit()
        sys.stderr.write(f"😴 Sleeping: Deactivated due to {IDLE_TIMEOUT_SECONDS} seconds of inactivity.\n")
        sys.exit(0)  # Exit the script
        
    if not listening:
        time.sleep(0.5)
        return

    try:
        sys.stderr.write("⏳ Listening...\n")

        # Give user a chance to start speaking (Blocks for a maximum of 3 seconds)
        audio = recognizer.listen(source, timeout=3, phrase_time_limit=10)

        sys.stderr.write("🧠 Recognizing...\n")

        # Recognize using Google STT
        text = recognizer.recognize_google(audio, language="en-IN")
        
        # 2. Timer is ONLY reset *after* successful recognition.
        last_activity_time = time.time()
        
        sys.stderr.write(f"✅ Recognized and copied: {text[:40]}...\n")

        # Copy text to the Wayland clipboard (wl-copy)
        subprocess.run([CLIPBOARD_COMMAND, "--foreground"], input=text.encode("utf-8"))

    except sr.UnknownValueError:
        sys.stderr.write("❌ Didn't catch that (unintelligible audio).\n")
    except sr.WaitTimeoutError:
        sys.stderr.write("🤷 Silence detected.\n")
    except Exception as e:
        sys.stderr.write(f"🔥 Unexpected error: {e}\n")


# --- Main Execution ---
if __name__ == "__main__":
    
    # --- Write PID to lock file on startup ---
    try:
        # Write PID to lock file
        with open(LOCK_FILE, 'w') as f:
            f.write(str(os.getpid()))
        # Ensure cleanup runs if the script exits (manual kill or crash)
        atexit.register(cleanup_and_exit)
        
    except Exception as e:
        sys.stderr.write(f"[ERROR] Could not create lock file: {e}\n")
        sys.exit(1)

    sys.stderr.write("🎙️ Voice daemon starting. Ready.\n")

    try:
        with mic as source:
            sys.stderr.write("🎧 Adjusting for ambient noise...\n")
            recognizer.adjust_for_ambient_noise(source, duration=1.0) 
            sys.stderr.write("✅ Noise adjusted. Daemon active.\n")

            while True:
                run_stt(source)
                time.sleep(0.1)

    except Exception as e:
        sys.stderr.write(f"\nFATAL CRASH: {e}\n")
        sys.exit(1)
