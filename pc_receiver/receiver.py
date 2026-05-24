"""
EDI Sensor Data Receiver
========================
PC-side TCP server that receives sensor data from the Android app.

Features:
- Executes incoming COMMAND packets as real Windows keyboard output.
- Displays realistic sensor logs (EMG/Eye Tracker/SIP-PUFF/GYRO).
- Uses native SendInput first, then falls back to keybd_event if needed.

Usage:
  python receiver.py [--port PORT] [--no-save]

Requirements:
  pip install colorama
"""

import argparse
import csv
import ctypes
import json
import socket
from ctypes import wintypes
from datetime import datetime

# Optional colored output
try:
    from colorama import Fore, Style, init

    init()
except ImportError:

    class Fore:
        RED = GREEN = YELLOW = BLUE = MAGENTA = CYAN = WHITE = RESET = ""

    class Style:
        BRIGHT = RESET_ALL = ""


# =========================
# Windows keyboard injection
# =========================

# INPUT types
INPUT_MOUSE = 0
INPUT_KEYBOARD = 1
INPUT_HARDWARE = 2

# KEYEVENTF flags
KEYEVENTF_EXTENDEDKEY = 0x0001
KEYEVENTF_KEYUP = 0x0002
# We intentionally use VK path (not scan-code) to avoid layout/scancode issues.

# Virtual-Key constants
VK_TAB = 0x09
VK_RETURN = 0x0D
VK_SPACE = 0x20
VK_SHIFT = 0x10
VK_LEFT = 0x25
VK_UP = 0x26
VK_RIGHT = 0x27
VK_DOWN = 0x28

COMMAND_TO_VK = {
    "TAB": [VK_TAB],
    "SHIFT_TAB": [VK_SHIFT, VK_TAB],
    "ENTER": [VK_RETURN],
    "SPACE": [VK_SPACE],
    "ARROW_UP": [VK_UP],
    "ARROW_DOWN": [VK_DOWN],
    "ARROW_LEFT": [VK_LEFT],
    "ARROW_RIGHT": [VK_RIGHT],
}


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [
        ("dx", wintypes.LONG),
        ("dy", wintypes.LONG),
        ("mouseData", wintypes.DWORD),
        ("dwFlags", wintypes.DWORD),
        ("time", wintypes.DWORD),
        ("dwExtraInfo", ctypes.c_void_p),
    ]


class KEYBDINPUT(ctypes.Structure):
    _fields_ = [
        ("wVk", wintypes.WORD),
        ("wScan", wintypes.WORD),
        ("dwFlags", wintypes.DWORD),
        ("time", wintypes.DWORD),
        ("dwExtraInfo", ctypes.c_void_p),
    ]


class HARDWAREINPUT(ctypes.Structure):
    _fields_ = [
        ("uMsg", wintypes.DWORD),
        ("wParamL", wintypes.WORD),
        ("wParamH", wintypes.WORD),
    ]


class INPUTUNION(ctypes.Union):
    _fields_ = [
        ("mi", MOUSEINPUT),
        ("ki", KEYBDINPUT),
        ("hi", HARDWAREINPUT),
    ]


class INPUT(ctypes.Structure):
    _anonymous_ = ("u",)
    _fields_ = [
        ("type", wintypes.DWORD),
        ("u", INPUTUNION),
    ]


class KeyboardExecutor:
    """Executes mapped Windows keyboard/mouse commands using SendInput with keybd_event fallback."""

    def __init__(self):
        self.available = False
        self.last_error_reason = ""
        self.user32 = None
        self.SendInput = None
        self.keybd_event = None

        try:
            self.user32 = ctypes.WinDLL("user32", use_last_error=True)

            self.SendInput = self.user32.SendInput
            self.SendInput.argtypes = (
                wintypes.UINT,
                ctypes.POINTER(INPUT),
                ctypes.c_int,
            )
            self.SendInput.restype = wintypes.UINT

            self.keybd_event = self.user32.keybd_event
            self.keybd_event.argtypes = (
                wintypes.BYTE,
                wintypes.BYTE,
                wintypes.DWORD,
                ctypes.c_void_p,
            )
            self.keybd_event.restype = None

            self.available = True
        except Exception as e:
            self.last_error_reason = f"Cannot initialize user32 APIs: {e}"

    def _sendinput_key(
        self, vk: int, key_up: bool = False, extended: bool = False
    ) -> bool:
        flags = KEYEVENTF_KEYUP if key_up else 0
        if extended:
            flags |= KEYEVENTF_EXTENDEDKEY

        inp = INPUT()
        inp.type = INPUT_KEYBOARD
        inp.ki = KEYBDINPUT(
            wVk=vk,
            wScan=0,
            dwFlags=flags,
            time=0,
            dwExtraInfo=None,
        )

        sent = self.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))
        if sent != 1:
            err = ctypes.get_last_error()
            self.last_error_reason = (
                f"SendInput failed (vk=0x{vk:02X}, key_up={key_up}, err={err})"
            )
            return False
        return True

    def _keybd_event_key(
        self, vk: int, key_up: bool = False, extended: bool = False
    ) -> bool:
        flags = KEYEVENTF_KEYUP if key_up else 0
        if extended:
            flags |= KEYEVENTF_EXTENDEDKEY
        try:
            self.keybd_event(vk, 0, flags, None)
            return True
        except Exception as e:
            self.last_error_reason = f"keybd_event exception (vk=0x{vk:02X}): {e}"
            return False

    def _is_extended_vk(self, vk: int) -> bool:
        return vk in (VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN)

    def _tap_vk(self, vk: int) -> bool:
        ext = self._is_extended_vk(vk)

        # Try SendInput
        if self._sendinput_key(vk, key_up=False, extended=ext) and self._sendinput_key(
            vk, key_up=True, extended=ext
        ):
            return True

        # Fallback to keybd_event
        if self._keybd_event_key(
            vk, key_up=False, extended=ext
        ) and self._keybd_event_key(vk, key_up=True, extended=ext):
            self.last_error_reason = "SendInput failed, used keybd_event fallback"
            return True

        return False

    def execute(self, command: str) -> bool:
        self.last_error_reason = ""

        if not self.available:
            self.last_error_reason = "Keyboard injector not available"
            return False

        cmd = (command or "").upper()

        try:
            # Mouse cursor movement commands
            if cmd == "CURSOR_LEFT":
                return self._move_cursor_relative(-10, 0)
            if cmd == "CURSOR_RIGHT":
                return self._move_cursor_relative(10, 0)
            if cmd == "CURSOR_UP":
                return self._move_cursor_relative(0, -10)
            if cmd == "CURSOR_DOWN":
                return self._move_cursor_relative(0, 10)
            if cmd == "LEFT_CLICK":
                return self._left_click()
            if cmd == "SCROLL_UP":
                return self._scroll_vertical(120)
            if cmd == "SCROLL_DOWN":
                return self._scroll_vertical(-120)

            if cmd not in COMMAND_TO_VK:
                self.last_error_reason = f"Unknown command: {cmd}"
                return False

            # Combo: SHIFT + TAB
            if cmd == "SHIFT_TAB":
                # Down SHIFT
                shift_ext = self._is_extended_vk(VK_SHIFT)
                if not self._sendinput_key(VK_SHIFT, key_up=False, extended=shift_ext):
                    if not self._keybd_event_key(
                        VK_SHIFT, key_up=False, extended=shift_ext
                    ):
                        return False

                # Tap TAB
                if not self._tap_vk(VK_TAB):
                    # Ensure SHIFT released on failure path
                    self._sendinput_key(VK_SHIFT, key_up=True, extended=shift_ext)
                    self._keybd_event_key(VK_SHIFT, key_up=True, extended=shift_ext)
                    return False

                # Up SHIFT
                if not self._sendinput_key(VK_SHIFT, key_up=True, extended=shift_ext):
                    if not self._keybd_event_key(
                        VK_SHIFT, key_up=True, extended=shift_ext
                    ):
                        return False

                return True

            # Single key
            vk = COMMAND_TO_VK[cmd][0]
            return self._tap_vk(vk)

        except Exception as e:
            self.last_error_reason = f"Exception during execute: {e}"
            return False

    def _move_cursor_relative(self, dx: int, dy: int) -> bool:
        try:
            x = self.user32.GetSystemMetrics(0)
            y = self.user32.GetSystemMetrics(1)
            pt = wintypes.POINT()
            if not self.user32.GetCursorPos(ctypes.byref(pt)):
                err = ctypes.get_last_error()
                self.last_error_reason = f"GetCursorPos failed (err={err})"
                return False

            new_x = max(0, min(x - 1, pt.x + dx))
            new_y = max(0, min(y - 1, pt.y + dy))

            if not self.user32.SetCursorPos(new_x, new_y):
                err = ctypes.get_last_error()
                self.last_error_reason = f"SetCursorPos failed (err={err})"
                return False
            return True
        except Exception as e:
            self.last_error_reason = f"Cursor move exception: {e}"
            return False

    def _left_click(self) -> bool:
        MOUSEEVENTF_LEFTDOWN = 0x0002
        MOUSEEVENTF_LEFTUP = 0x0004
        try:
            # mouse down
            inp_down = INPUT()
            inp_down.type = INPUT_MOUSE
            inp_down.mi = MOUSEINPUT(
                dx=0,
                dy=0,
                mouseData=0,
                dwFlags=MOUSEEVENTF_LEFTDOWN,
                time=0,
                dwExtraInfo=None,
            )
            sent_down = self.SendInput(1, ctypes.byref(inp_down), ctypes.sizeof(INPUT))

            # mouse up
            inp_up = INPUT()
            inp_up.type = INPUT_MOUSE
            inp_up.mi = MOUSEINPUT(
                dx=0,
                dy=0,
                mouseData=0,
                dwFlags=MOUSEEVENTF_LEFTUP,
                time=0,
                dwExtraInfo=None,
            )
            sent_up = self.SendInput(1, ctypes.byref(inp_up), ctypes.sizeof(INPUT))

            if sent_down != 1 or sent_up != 1:
                err = ctypes.get_last_error()
                self.last_error_reason = f"Mouse click SendInput failed (err={err})"
                return False

            return True
        except Exception as e:
            self.last_error_reason = f"Left click exception: {e}"
            return False

    def _scroll_vertical(self, delta: int) -> bool:
        MOUSEEVENTF_WHEEL = 0x0800
        try:
            inp = INPUT()
            inp.type = INPUT_MOUSE
            inp.mi = MOUSEINPUT(
                dx=0,
                dy=0,
                mouseData=delta,
                dwFlags=MOUSEEVENTF_WHEEL,
                time=0,
                dwExtraInfo=None,
            )

            sent = self.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))
            if sent != 1:
                err = ctypes.get_last_error()
                self.last_error_reason = f"Mouse wheel SendInput failed (err={err})"
                return False

            return True
        except Exception as e:
            self.last_error_reason = f"Mouse wheel exception: {e}"
            return False


# =========================
# TCP receiver
# =========================


class SensorReceiver:
    def __init__(self, port=5000, save_data=True):
        self.port = port
        self.server_socket = None
        self.running = False
        self.message_count = 0
        self.command_count = 0
        self.command_ok = 0
        self.command_fail = 0
        self.last_gyro = None
        self.save_data = save_data
        self.csv_timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        self.csv_files = {}
        self.csv_writers = {}
        self.keyboard = KeyboardExecutor()
        # Once true, EMG/Eye Tracker/SIPPUFF/GYRO fallback mapping is disabled to avoid duplicate key presses.
        self.command_packets_seen = False

    def start(self):
        self.server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)

        try:
            self.server_socket.bind(("0.0.0.0", self.port))
            self.server_socket.listen(1)
            self.running = True

            print(f"\n{Style.BRIGHT}{'=' * 72}")
            print("  EDI Sensor Data Receiver + Windows Keyboard Output")
            print(f"{'=' * 72}{Style.RESET_ALL}")
            print(f"\n{Fore.GREEN}Server listening on port {self.port}{Fore.RESET}")
            print(f"\n{Fore.YELLOW}ADB reverse command:{Fore.RESET}")
            print(
                f"  {Style.BRIGHT}adb reverse tcp:{self.port} tcp:{self.port}{Style.RESET_ALL}"
            )

            if self.keyboard.available:
                print(f"{Fore.GREEN}Keyboard output: ENABLED{Fore.RESET}")
            else:
                print(
                    f"{Fore.RED}Keyboard output: DISABLED - {self.keyboard.last_error_reason}{Fore.RESET}"
                )

            if self.save_data:
                print(
                    f"{Fore.GREEN}CSV saving: ENABLED (one file per streamed sensor){Fore.RESET}"
                )

            print(
                f"\n{Fore.CYAN}Waiting for connection from Android app...{Fore.RESET}\n"
            )

            while self.running:
                try:
                    client_socket, address = self.server_socket.accept()
                    print(f"\n{Fore.GREEN}{'=' * 72}")
                    print(f"  ✓ CLIENT CONNECTED: {address}")
                    print(f"{'=' * 72}{Fore.RESET}")
                    print(f"\n{Fore.CYAN}Receiving data...{Fore.RESET}\n")
                    self.handle_client(client_socket)
                except socket.error:
                    if self.running:
                        raise

        except KeyboardInterrupt:
            print(f"\n{Fore.YELLOW}Shutting down...{Fore.RESET}")
        finally:
            self.stop()

    def handle_client(self, client_socket):
        buffer = ""
        try:
            while self.running:
                data = client_socket.recv(4096)
                if not data:
                    print(f"{Fore.RED}Client disconnected{Fore.RESET}")
                    break

                buffer += data.decode("utf-8", errors="replace")
                while "\n" in buffer:
                    line, buffer = buffer.split("\n", 1)
                    line = line.strip()
                    if line:
                        self.process_message(line)

        except socket.error as e:
            print(f"{Fore.RED}Socket error: {e}{Fore.RESET}")
        finally:
            client_socket.close()

    def process_message(self, message):
        try:
            data = json.loads(message)
            self.message_count += 1

            sensor_type = data.get("type", "UNKNOWN")
            timestamp = data.get("timestamp", 0)
            payload = data.get("payload", {})

            if self.save_data and sensor_type != "COMMAND":
                self.save_sensor_csv(sensor_type, timestamp, payload)

            time_str = datetime.fromtimestamp(timestamp / 1000).strftime("%H:%M:%S.%f")[
                :-3
            ]

            if sensor_type == "COMMAND":
                self.command_packets_seen = True
                self.display_and_execute_command(time_str, payload)
            elif sensor_type == "GYRO":
                if not self.command_packets_seen:
                    fallback_command = self.map_sensor_packet_to_command(
                        sensor_type, payload
                    )
                    if fallback_command:
                        self.display_and_execute_command(
                            time_str,
                            {
                                "command": fallback_command,
                                "sensor_type": sensor_type,
                                "action": payload.get("action", "UNKNOWN"),
                            },
                        )
                self.display_gyro(time_str, payload)
            elif sensor_type == "EMG":
                if not self.command_packets_seen:
                    fallback_command = self.map_sensor_packet_to_command(
                        sensor_type, payload
                    )
                    if fallback_command:
                        self.display_and_execute_command(
                            time_str,
                            {
                                "command": fallback_command,
                                "sensor_type": sensor_type,
                                "action": payload.get("action", "UNKNOWN"),
                            },
                        )
                self.display_emg(time_str, payload)
            elif sensor_type == "EOG":
                if not self.command_packets_seen:
                    fallback_command = self.map_sensor_packet_to_command(
                        sensor_type, payload
                    )
                    if fallback_command:
                        self.display_and_execute_command(
                            time_str,
                            {
                                "command": fallback_command,
                                "sensor_type": sensor_type,
                                "action": payload.get("action", "UNKNOWN"),
                            },
                        )
                self.display_eog(time_str, payload)
            elif sensor_type == "SIPPUFF":
                if not self.command_packets_seen:
                    fallback_command = self.map_sensor_packet_to_command(
                        sensor_type, payload
                    )
                    if fallback_command:
                        self.display_and_execute_command(
                            time_str,
                            {
                                "command": fallback_command,
                                "sensor_type": sensor_type,
                                "action": payload.get("action", "UNKNOWN"),
                            },
                        )
                self.display_sippuff(time_str, payload)
            else:
                print(f"[{time_str}] {Fore.WHITE}Unknown: {data}{Fore.RESET}")

        except json.JSONDecodeError as e:
            print(f"{Fore.RED}JSON Error: {e} - {message[:100]}{Fore.RESET}")
        except Exception as e:
            print(f"{Fore.RED}Processing error: {e}{Fore.RESET}")

    def map_sensor_packet_to_command(self, sensor_type, payload):
        action = str(payload.get("action", "")).strip()
        if not action:
            return None

        stype = str(sensor_type or "").upper()

        if stype == "EMG":
            mapping = {
                "moveUp": "TAB",
                "moveDown": "ENTER",
                "moveLeft": "SHIFT_TAB",
                "moveRight": "ARROW_DOWN",
                "strongContraction": "ARROW_UP",
            }
            return mapping.get(action)

        if stype == "EOG":
            mapping = {
                "lookUp": "CURSOR_UP",
                "lookDown": "CURSOR_DOWN",
                "lookLeft": "CURSOR_LEFT",
                "lookRight": "CURSOR_RIGHT",
                "blink": "LEFT_CLICK",
            }
            return mapping.get(action)

        if stype == "SIPPUFF":
            mapping = {
                "sip": "TAB",
                "puff": "ENTER",
                "doublePuff": "SHIFT_TAB",
                "doubleSip": "SPACE",
            }
            return mapping.get(action)

        if stype == "GYRO":
            mapping = {
                "tiltRight": "TAB",
                "tiltLeft": "SHIFT_TAB",
                "forwardTilt": "ENTER",
                "backTilt": "SPACE",
            }
            return mapping.get(action)

        return None

    def sensor_csv_key(self, sensor_type):
        mapping = {
            "GYRO": "gyro",
            "EMG": "emg",
            "EOG": "eye_tracker",
            "SIPPUFF": "sip_puff",
        }
        return mapping.get(str(sensor_type or "").upper())

    def csv_header_for_sensor(self, sensor_key):
        if sensor_key == "gyro":
            return ["timestamp_iso", "timestamp_ms", "action", "x", "y", "z"]
        if sensor_key == "emg":
            return [
                "timestamp_iso",
                "timestamp_ms",
                "action",
                "sample_rate",
                "sample_index",
                "value_microvolts",
            ]
        if sensor_key == "eye_tracker":
            return [
                "timestamp_iso",
                "timestamp_ms",
                "action",
                "sample_rate",
                "sample_index",
                "gaze_x",
                "gaze_y",
                "blink",
                "valid",
                "pupil_mm",
                "signal_value",
            ]
        if sensor_key == "sip_puff":
            return [
                "timestamp_iso",
                "timestamp_ms",
                "action",
                "sample_rate",
                "sample_index",
                "value_pressure",
            ]
        return None

    def ensure_csv_writer(self, sensor_type):
        sensor_key = self.sensor_csv_key(sensor_type)
        if not sensor_key:
            return None

        if sensor_key in self.csv_writers:
            return self.csv_writers[sensor_key]

        filename = f"{sensor_key}_{self.csv_timestamp}.csv"
        file_handle = open(filename, "w", newline="", encoding="utf-8")
        writer = csv.writer(file_handle)
        header = self.csv_header_for_sensor(sensor_key)
        if header:
            writer.writerow(header)

        self.csv_files[sensor_key] = file_handle
        self.csv_writers[sensor_key] = writer
        print(f"{Fore.GREEN}Saving {sensor_key} data to: {filename}{Fore.RESET}")
        return writer

    def save_sensor_csv(self, sensor_type, timestamp, payload):
        sensor_key = self.sensor_csv_key(sensor_type)
        writer = self.ensure_csv_writer(sensor_type)
        if not sensor_key or writer is None:
            return

        timestamp_iso = datetime.fromtimestamp(timestamp / 1000).isoformat()
        action = payload.get("action", "")
        sample_rate = payload.get("sample_rate", "")

        if sensor_key == "gyro":
            writer.writerow(
                [
                    timestamp_iso,
                    timestamp,
                    action,
                    payload.get("x", 0),
                    payload.get("y", 0),
                    payload.get("z", 0),
                ]
            )
            self.csv_files[sensor_key].flush()
            return

        samples = payload.get("samples", [])

        if sensor_key == "emg":
            for index, value in enumerate(samples):
                writer.writerow(
                    [timestamp_iso, timestamp, action, sample_rate, index, value]
                )
            self.csv_files[sensor_key].flush()
            return

        if sensor_key == "sip_puff":
            for index, value in enumerate(samples):
                writer.writerow(
                    [timestamp_iso, timestamp, action, sample_rate, index, value]
                )
            self.csv_files[sensor_key].flush()
            return

        if sensor_key == "eye_tracker":
            for index, sample in enumerate(samples):
                if isinstance(sample, dict):
                    writer.writerow(
                        [
                            timestamp_iso,
                            timestamp,
                            action,
                            sample_rate,
                            index,
                            sample.get("gaze_x", ""),
                            sample.get("gaze_y", ""),
                            sample.get("blink", 0),
                            sample.get("valid", 1),
                            sample.get("pupil_mm", ""),
                            "",
                        ]
                    )
                else:
                    writer.writerow(
                        [
                            timestamp_iso,
                            timestamp,
                            action,
                            sample_rate,
                            index,
                            "",
                            "",
                            "",
                            "",
                            "",
                            sample,
                        ]
                    )
            self.csv_files[sensor_key].flush()
            return

    def display_and_execute_command(self, time_str, payload):
        command = payload.get("command", "UNKNOWN")
        sensor = payload.get("sensor_type", "UNKNOWN")
        action = payload.get("action", "UNKNOWN")

        self.command_count += 1
        success = self.keyboard.execute(command)

        if success:
            self.command_ok += 1
            status = f"{Fore.GREEN}EXECUTED{Fore.RESET}"
            reason = self.keyboard.last_error_reason
        else:
            self.command_fail += 1
            status = f"{Fore.RED}FAILED{Fore.RESET}"
            reason = self.keyboard.last_error_reason or "No failure detail"

        print()
        if reason:
            print(
                f"[{time_str}] {Fore.MAGENTA}{Style.BRIGHT}COMMAND{Style.RESET_ALL} "
                f"{Fore.WHITE}{command}{Fore.RESET} | Sensor: {sensor} | Action: {action} | "
                f"{status} | Info: {reason}"
            )
        else:
            print(
                f"[{time_str}] {Fore.MAGENTA}{Style.BRIGHT}COMMAND{Style.RESET_ALL} "
                f"{Fore.WHITE}{command}{Fore.RESET} | Sensor: {sensor} | Action: {action} | {status}"
            )

    def display_gyro(self, time_str, payload):
        x = payload.get("x", 0)
        y = payload.get("y", 0)
        z = payload.get("z", 0)

        print(
            f"\r[{time_str}] {Fore.MAGENTA}GYRO{Fore.RESET} "
            f"X:{x:+7.3f} Y:{y:+7.3f} Z:{z:+7.3f}  "
            f"[msgs:{self.message_count} cmds:{self.command_count} ok:{self.command_ok} fail:{self.command_fail}]",
            end="",
            flush=True,
        )
        self.last_gyro = payload

    def display_emg(self, time_str, payload):
        print()
        action = payload.get("action", "unknown")
        samples = payload.get("samples", [])
        sample_rate = payload.get("sample_rate", 0)

        if samples:
            min_val = min(samples)
            max_val = max(samples)
            rms = (sum(s**2 for s in samples) / len(samples)) ** 0.5
        else:
            min_val = max_val = rms = 0

        print(
            f"[{time_str}] {Fore.YELLOW}{Style.BRIGHT}EMG{Style.RESET_ALL} "
            f"{Fore.WHITE}Action: {action}{Fore.RESET} | "
            f"Samples: {len(samples)} @ {sample_rate}Hz | "
            f"Range: [{min_val:.1f}, {max_val:.1f}] µV | RMS: {rms:.1f} µV"
        )

    def display_eog(self, time_str, payload):
        print()
        action = payload.get("action", "unknown")
        samples = payload.get("samples", [])
        sample_rate = payload.get("sample_rate", 0)

        if samples and isinstance(samples[0], dict):
            valid_samples = [s for s in samples if s.get("valid", 1)]
            latest = valid_samples[-1] if valid_samples else samples[-1]
            gaze_x = latest.get("gaze_x", 0.5)
            gaze_y = latest.get("gaze_y", 0.5)
            blink_count = sum(1 for s in samples if s.get("blink", 0))
            avg_pupil = (
                sum(float(s.get("pupil_mm", 0)) for s in samples) / len(samples)
                if samples
                else 0
            )

            print(
                f"[{time_str}] {Fore.BLUE}{Style.BRIGHT}EYE TRACKER{Style.RESET_ALL} "
                f"{Fore.WHITE}Action: {action}{Fore.RESET} | "
                f"Samples: {len(samples)} @ {sample_rate}Hz | "
                f"Gaze: ({gaze_x:.3f}, {gaze_y:.3f}) | "
                f"Blink Samples: {blink_count} | Pupil: {avg_pupil:.2f} mm"
            )
        else:
            if samples:
                min_val = min(samples)
                max_val = max(samples)
            else:
                min_val = max_val = 0

            print(
                f"[{time_str}] {Fore.BLUE}{Style.BRIGHT}EYE TRACKER{Style.RESET_ALL} "
                f"{Fore.WHITE}Action: {action}{Fore.RESET} | "
                f"Samples: {len(samples)} @ {sample_rate}Hz | "
                f"Range: [{min_val:.1f}, {max_val:.1f}]"
            )

    def display_sippuff(self, time_str, payload):
        print()
        action = payload.get("action", "unknown")
        samples = payload.get("samples", [])
        sample_rate = payload.get("sample_rate", 0)

        peak = max(samples, key=abs) if samples else 0
        color = Fore.CYAN if "sip" in action.lower() else Fore.GREEN

        print(
            f"[{time_str}] {color}{Style.BRIGHT}SIP-PUFF{Style.RESET_ALL} "
            f"{Fore.WHITE}Action: {action.upper()}{Fore.RESET} | "
            f"Samples: {len(samples)} @ {sample_rate}Hz | Peak: {peak:.1f} units"
        )

    def stop(self):
        self.running = False
        if self.server_socket:
            self.server_socket.close()
        for file_handle in self.csv_files.values():
            file_handle.close()
        if self.csv_files:
            print(f"\n{Fore.GREEN}CSV data saved to files.{Fore.RESET}")

        print(
            f"\n{Fore.GREEN}Total messages received: {self.message_count}{Fore.RESET}"
        )
        print(
            f"{Fore.GREEN}Commands: total={self.command_count}, ok={self.command_ok}, fail={self.command_fail}{Fore.RESET}"
        )


def main():
    parser = argparse.ArgumentParser(description="EDI Sensor Data Receiver")
    parser.add_argument(
        "--port", "-p", type=int, default=5000, help="Port to listen on (default: 5000)"
    )
    parser.add_argument(
        "--no-save",
        action="store_true",
        help="Disable per-sensor CSV saving",
    )
    args = parser.parse_args()

    receiver = SensorReceiver(port=args.port, save_data=not args.no_save)
    receiver.start()


if __name__ == "__main__":
    main()
