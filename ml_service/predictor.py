import os
import sqlite3
import pandas as pd
from flask import Flask, request, jsonify
from flask_cors import CORS
from sklearn.neighbors import KNeighborsRegressor
from sklearn.preprocessing import LabelEncoder
import numpy as np

app = Flask(__name__)
CORS(app)

# --- Configuration ---
# Path to the SQLite database written by the Flutter app.
# Override with the THERMOSENSE_DB environment variable, or pass "db_path" in the request body.
# On Windows the Flutter desktop build stores it under:
#   %LOCALAPPDATA%\akilli_kombin_onerisi\... or iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db
DB_NAME = os.environ.get(
    'THERMOSENSE_DB',
    os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sensor_data.db'),
)

class KNNPredictor:
    def __init__(self):
        self.model = KNeighborsRegressor(n_neighbors=7)  # Increased from 3 to 7
        self.le_location = LabelEncoder()
        self.le_time = LabelEncoder()
        self.is_trained = False
        self.data_cache = None  # Cache for fallback predictions

    def load_data(self, db_path):
        if not os.path.exists(db_path):
            print(f"Warning: Database not found at {db_path}")
            return None
        
        try:
            conn = sqlite3.connect(db_path)
            df = pd.read_sql_query("SELECT * FROM temperature_records", conn)
            conn.close()
            self.data_cache = df  # Cache data for fallback
            return df
        except Exception as e:
            print(f"Error loading database: {e}")
            return None

    def train(self, df):
        if df is None or len(df) < 7:
            print(f"Not enough data to train KNN (minimum 7 records required, got {len(df) if df is not None else 0}).")
            return False

        # Features: location_name, time_category, month
        # Target: temperature
        
        X = df[['location_name', 'time_category', 'month']].copy()
        y = df['temperature']

        X['location_name'] = self.le_location.fit_transform(X['location_name'])
        X['time_category'] = self.le_time.fit_transform(X['time_category'])

        self.model.fit(X, y)
        self.is_trained = True
        print(f"Model trained successfully with {len(df)} records.")
        return True

    def predict(self, location, time_cat, month):
        if not self.is_trained:
            return self._fallback_predict(location, time_cat, month)
        
        try:
            # Handle unseen labels gracefully
            loc_enc = self.le_location.transform([location])[0] if location in self.le_location.classes_ else -1
            time_enc = self.le_time.transform([time_cat])[0] if time_cat in self.le_time.classes_ else -1
            
            if loc_enc == -1 or time_enc == -1:
                return self._fallback_predict(location, time_cat, month)

            X_new = pd.DataFrame([[loc_enc, time_enc, month]], 
                                columns=['location_name', 'time_category', 'month'])
            prediction = self.model.predict(X_new)
            return float(prediction[0])
        except Exception as e:
            print(f"Prediction error: {e}")
            return self._fallback_predict(location, time_cat, month)
    
    def _fallback_predict(self, location, time_cat, month):
        """Fallback to simple average when KNN fails or insufficient data"""
        if self.data_cache is None or len(self.data_cache) == 0:
            return None
        
        # Filter data matching the query
        filtered = self.data_cache[
            (self.data_cache['location_name'] == location) &
            (self.data_cache['time_category'] == time_cat) &
            (self.data_cache['month'] == month)
        ]
        
        if len(filtered) > 0:
            avg_temp = filtered['temperature'].mean()
            print(f"Fallback prediction (avg of {len(filtered)} matching records): {avg_temp:.2f}°C")
            return float(avg_temp)
        
        # If no exact match, try just location and month
        filtered = self.data_cache[
            (self.data_cache['location_name'] == location) &
            (self.data_cache['month'] == month)
        ]
        
        if len(filtered) > 0:
            avg_temp = filtered['temperature'].mean()
            print(f"Fallback prediction (avg of {len(filtered)} records for location+month): {avg_temp:.2f}°C")
            return float(avg_temp)
        
        return None

predictor = KNNPredictor()

@app.route('/predict', methods=['POST'])
def get_prediction():
    data = request.json
    location = data.get('location')
    time_cat = data.get('time_category') # Morning, Afternoon, Night
    month = data.get('month') # 1-12

    # Relative path check or absolute path if provided
    db_path = data.get('db_path', DB_NAME)

    df = predictor.load_data(db_path)
    if predictor.train(df):
        result = predictor.predict(location, time_cat, month)
        if result is not None:
            return jsonify({'prediction': result, 'status': 'success'})
        else:
            return jsonify({'error': 'Could not predict for this specific input', 'status': 'fail'}), 400
    else:
        return jsonify({'error': 'Not enough data in database to train model', 'status': 'fail'}), 400

@app.route('/status', methods=['GET'])
def get_status():
    return jsonify({'server': 'running', 'trained': predictor.is_trained})

if __name__ == '__main__':
    # On Windows, you might want to find the DB automatically
    # For now, we assume it's in the same folder or path is passed via API
    app.run(host='0.0.0.0', port=5000, debug=True)
