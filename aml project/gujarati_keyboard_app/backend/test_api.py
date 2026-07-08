import requests
import json
import sys

BASE_URL = "http://localhost:8000"

def test_health():
    try:
        response = requests.get(f"{BASE_URL}/health")
        if response.status_code == 200:
            print("[PASS] /health check passed")
            print(json.dumps(response.json(), indent=2))
            return True
        else:
            print(f"[FAIL] /health check failed: {response.status_code}")
            return False
    except requests.exceptions.ConnectionError:
        print("[FAIL] Could not connect to server. Is it running?")
        return False

def test_predict():
    payload = {
        "text": "ગુજરાત ",
        "num_suggestions": 3,
        "temperature": 0.6
    }
    try:
        response = requests.post(f"{BASE_URL}/predict", json=payload)
        if response.status_code == 200:
            print("[PASS] /predict check passed")
            # Avoid printing non-ascii in response if it contains Gujarati
            # print(json.dumps(response.json(), indent=2)) 
            # Actually response contains Gujarati, so printing it might fail too
            print(f"Response received: {len(response.text)} bytes")
            return True
        else:
            print(f"[FAIL] /predict check failed: {response.status_code}")
            return False
    except Exception as e:
        print(f"[FAIL] Predict error: {e}")
        return False

if __name__ == "__main__":
    print("Testing Gujarati Keyboard Backend...")
    if test_health():
        test_predict()
    else:
        sys.exit(1)
