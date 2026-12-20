#!/usr/bin/env python
import sys
import obsws_python as obs

HOST = "localhost"
PORT = 4455
import os
try:
    PASSWORD = open(os.path.expanduser("~/.config/rice/obs-password")).read().strip()
except OSError:
    PASSWORD = ""

CAMERA_SCENE = "Scene"
CAMERA_SOURCE = "Video Capture Device (V4L2)"
CAMERA_KIND = "v4l2_input"
CAMERA_SETTINGS = {"device_id": "/dev/video0", "input": 0, "pixelformat": 1196444237}

VALID_ACTIONS = ("start", "stop", "toggle-pause", "toggle-mute-desktop", "toggle-mute-mic", "add-webcam", "remove-webcam", "status")

def camera_present(req):
    try:
        req.get_scene_item_id(CAMERA_SCENE, CAMERA_SOURCE)
        return True
    except Exception:
        return False

def main():
    if len(sys.argv) != 2 or sys.argv[1] not in VALID_ACTIONS:
        print(f"Usage: obs-control.py [{'|'.join(VALID_ACTIONS)}]", file=sys.stderr)
        sys.exit(1)

    action = sys.argv[1]

    try:
        req = obs.ReqClient(host=HOST, port=PORT, password=PASSWORD)

        if action == "start":
            req.start_record()
            print("OK|start")
        elif action == "stop":
            req.stop_record()
            print("OK|stop")
        elif action == "toggle-pause":
            status = req.get_record_status()
            if not status.output_active:
                print("ERR|not recording")
                sys.exit(1)
            if status.output_paused:
                req.resume_record()
                print("OK|resumed")
            else:
                req.pause_record()
                print("OK|paused")
        elif action == "toggle-mute-desktop":
            muted = req.toggle_input_mute("Desktop Audio")
            print(f"OK|desktop-muted|{1 if muted.input_muted else 0}")
        elif action == "toggle-mute-mic":
            muted = req.toggle_input_mute("Mic/Aux")
            print(f"OK|mic-muted|{1 if muted.input_muted else 0}")
        elif action == "add-webcam":
            if camera_present(req):
                print("ERR|already present")
                sys.exit(1)
            req.create_input(CAMERA_SCENE, CAMERA_SOURCE, CAMERA_KIND, CAMERA_SETTINGS, True)
            print("OK|webcam-added")
        elif action == "remove-webcam":
            if not camera_present(req):
                print("ERR|not present")
                sys.exit(1)
            req.remove_input(CAMERA_SOURCE)
            print("OK|webcam-removed")
        elif action == "status":
            desktop = req.get_input_mute("Desktop Audio")
            mic = req.get_input_mute("Mic/Aux")
            print(f"STATUS|desktop-muted={1 if desktop.input_muted else 0}|mic-muted={1 if mic.input_muted else 0}|camera-present={1 if camera_present(req) else 0}")

    except Exception as e:
        print(f"ERR|{e}")
        sys.exit(1)

if __name__ == "__main__":
    main()