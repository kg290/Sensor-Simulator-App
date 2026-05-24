"""
Quick connection test - just checks if receiver is listening
"""
import socket
import sys

def test_connection(host='127.0.0.1', port=5000):
    print(f"Testing connection to {host}:{port}...")
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(3)
        sock.connect((host, port))
        sock.close()
        print(f"SUCCESS: Receiver is accepting connections!")
        return True
    except ConnectionRefusedError:
        print(f"FAILED: Connection refused - receiver not running?")
        return False
    except socket.timeout:
        print(f"FAILED: Connection timed out")
        return False
    except Exception as e:
        print(f"FAILED: {e}")
        return False

if __name__ == '__main__':
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5000
    success = test_connection(port=port)
    sys.exit(0 if success else 1)
