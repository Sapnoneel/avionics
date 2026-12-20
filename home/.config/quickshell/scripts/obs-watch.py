#!/usr/bin/env python
import sys
import time
import obsws_python as obs

HOST = "localhost"
PORT = 4455
import os
try:
    PASSWORD = open(os.path.expanduser("~/.config/rice/obs-password")).read().strip()
except OSError:
    PASSWORD = ""
HEARTBEAT_INTERVAL = 3         #seconds between liveness checks

def state_suffix(output_state):
    #ex: "OBS_WEBSOCKET_OUTPUT_STARTED" -> "STARTED"
    prefix = "OBS_WEBSOCKET_OUTPUT_"
    if output_state.startswith(prefix):
        return output_state[len(prefix):]
    return output_state                      #unknown format,passing through raw rather than guessing

def emit(state, path):
    path = path if path else "-"
    print(f"RECSTATE|{state}|{path}", flush=True)

def on_record_state_changed(data):
    emit(state_suffix(data.output_state), data.output_path)

def main():
    while True:
        req = None
        ev = None
        try:
            #One-shot reuest client: get current state on (re)connect
            req = obs.ReqClient(host=HOST, port=PORT, password=PASSWORD)
            status = req.get_record_status()
            #GetRecordStatus has no path field - only output_active is reliable here
            emit("STARTED" if status.output_active else "STOPPED", "-")

            #Persistent event client: stream state changes
            ev = obs.EventClient(host=HOST, port=PORT, password=PASSWORD)
            ev.callback.register(on_record_state_changed)

            print("OBS_CONNECTED", flush=True)

            #Active heartbeat, not passive sleep:
            #EventClient's background thread can die silently when OBS closes, so poll ReqClient to actually detect that instead of assuming the connection is still alive
            #obsws-python's event client runs its own thread; block here
            while True:
                time.sleep(HEARTBEAT_INTERVAL)
                req.get_version()               #throws if the connection is actually dead

        except Exception as e:
            print(f"OBS_OFFLINE|{e}", flush=True)
            for client in (req, ev):
                if client is not None:
                    try:
                        client.disconnect()
                    except Exception:
                        pass
            time.sleep(3)                          #retry loop, ex: OBS not open yet / closed mid-session

if __name__ == "__main__":
    main()