"""
Simple test to verify the receiver is working.
This simulates what the Android app would send.
"""

import socket
import json
import time
import random
import math

def generate_emg_samples(num_samples=75):
    """Generate realistic EMG samples."""
    samples = []
    for i in range(num_samples):
        t = i / num_samples
        # Baseline noise
        sample = random.gauss(0, 20)
        # Activation burst
        if 0.1 < t < 0.8:
            envelope = 1.0 if 0.2 < t < 0.6 else (t - 0.1) / 0.1 if t < 0.2 else (0.8 - t) / 0.2
            sample += envelope * 300 * random.gauss(0, 1)
        samples.append(round(sample, 2))
    return samples

def generate_eog_samples(action, num_samples=100):
    """Generate realistic EOG samples."""
    samples = []
    for i in range(num_samples):
        t = i / num_samples
        sample = random.gauss(0, 15)
        
        if action == 'blink' and 0.2 < t < 0.45:
            if t < 0.3:
                sample += 250 * math.sin(math.pi * (t - 0.2) / 0.1)
            else:
                sample -= 125 * math.sin(math.pi * (t - 0.3) / 0.15)
        elif action in ['lookLeft', 'lookRight']:
            direction = -1 if action == 'lookLeft' else 1
            if t > 0.2:
                sample += direction * 150 * min(1, (t - 0.2) / 0.1)
        
        samples.append(round(sample, 2))
    return samples

def generate_gyro_data():
    """Generate gyroscope data."""
    return {
        'x': round(random.gauss(0, 0.5), 6),
        'y': round(random.gauss(0, 0.5), 6),
        'z': round(random.gauss(0, 0.2), 6),
    }

def main():
    print("EDI Sensor Test Client")
    print("=" * 40)
    print("Connecting to localhost:5000...")
    
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.connect(('127.0.0.1', 5000))
        print("Connected!")
        print()
        
        # Send some test data
        print("Sending test data...")
        
        # Send gyro data
        for i in range(10):
            data = {
                'type': 'GYRO',
                'source': 'SENSOR',
                'timestamp': int(time.time() * 1000),
                'payload': generate_gyro_data()
            }
            sock.send((json.dumps(data) + '\n').encode())
            time.sleep(0.02)
        print("  Sent 10 gyro samples")
        
        # Send EMG event
        data = {
            'type': 'EMG',
            'source': 'SIMULATION',
            'timestamp': int(time.time() * 1000),
            'payload': {
                'action': 'moveUp',
                'samples': generate_emg_samples(),
                'sample_rate': 250,
                'unit': 'microvolts'
            }
        }
        sock.send((json.dumps(data) + '\n').encode())
        print("  Sent EMG event (moveUp)")
        
        # Send EOG event
        data = {
            'type': 'EOG',
            'source': 'SIMULATION',
            'timestamp': int(time.time() * 1000),
            'payload': {
                'action': 'blink',
                'samples': generate_eog_samples('blink'),
                'sample_rate': 256,
                'unit': 'microvolts'
            }
        }
        sock.send((json.dumps(data) + '\n').encode())
        print("  Sent EOG event (blink)")
        
        # Send Sip-Puff event
        data = {
            'type': 'SIPPUFF',
            'source': 'SIMULATION',
            'timestamp': int(time.time() * 1000),
            'payload': {
                'action': 'sip',
                'samples': [round(random.gauss(-60, 5), 2) for _ in range(50)],
                'sample_rate': 100,
                'unit': 'pressure_units'
            }
        }
        sock.send((json.dumps(data) + '\n').encode())
        print("  Sent Sip-Puff event (sip)")
        
        # More gyro data
        for i in range(20):
            data = {
                'type': 'GYRO',
                'source': 'SENSOR',
                'timestamp': int(time.time() * 1000),
                'payload': generate_gyro_data()
            }
            sock.send((json.dumps(data) + '\n').encode())
            time.sleep(0.02)
        print("  Sent 20 more gyro samples")
        
        print()
        print("Test complete! Check the receiver output.")
        
        sock.close()
        
    except ConnectionRefusedError:
        print("ERROR: Connection refused!")
        print()
        print("Make sure the receiver is running:")
        print("  cd D:\\Hackathon\\EDIAPP\\pc_receiver")
        print("  python receiver.py")
    except Exception as e:
        print(f"ERROR: {e}")

if __name__ == '__main__':
    main()
