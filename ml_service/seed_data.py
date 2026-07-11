import sqlite3
import random
from datetime import datetime, timedelta
import os

# --- Configuration ---
# Update this to your actual database path
# For Windows Desktop Flutter app:
# C:\Users\<USER>\AppData\Local\akilli_kombin_onerisi\sensor_data.db
# --- Configuration ---
# Update this to your actual database path
# For Windows Desktop Flutter app:
DB_NAME = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db'


TIME_CATEGORIES = ['Morning', 'Afternoon', 'Night']
MONTHS = list(range(1, 13))

def get_existing_locations(cursor):
    locations = set()
    try:
        # Check saved_places first (Primary source)
        cursor.execute("SELECT name FROM saved_places")
        rows = cursor.fetchall()
        for row in rows:
            if row[0]: locations.add(row[0])
            
        # Check temperature_records as fallback
        cursor.execute("SELECT DISTINCT location_name FROM temperature_records")
        rows = cursor.fetchall()
        for row in rows:
            if row[0]: locations.add(row[0])
            
        return list(locations)
    except sqlite3.OperationalError:
        return list(locations)

def seed_database():
    if not os.path.exists(DB_NAME):
        print(f"Creating new database at {DB_NAME}")
    
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()

    # Create table if not exists
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS temperature_records(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            location_name TEXT,
            temperature REAL,
            time_category TEXT,
            month INTEGER,
            timestamp TEXT
        )
    ''')

    # Fetch existing locations from the app
    locations = get_existing_locations(cursor)
    
    if not locations:
        print("No existing locations found. Using defaults.")
        locations = ['Fakülte', 'Orta Kafe']
    else:
        print(f"Found existing locations: {locations}")

    print("Seeding data...")
    records_added = 0

    for loc in locations:
        for month in MONTHS:
            for time_cat in TIME_CATEGORIES:
                # Add 5 random records for each combination
                for _ in range(5):
                    # Realistic temperature logic based on month/time
                    base_temp = 20 # Average
                    month_adj = -10 if month in [12, 1, 2] else (10 if month in [6, 7, 8] else 0)
                    time_adj = -5 if time_cat == 'Night' else (5 if time_cat == 'Afternoon' else 0)
                    
                    # Add some randomness
                    final_temp = base_temp + month_adj + time_adj + random.uniform(-3, 3)
                    
                    timestamp = datetime(2025, month, random.randint(1, 28)).isoformat()
                    
                    cursor.execute('''
                        INSERT INTO temperature_records (location_name, temperature, time_category, month, timestamp)
                        VALUES (?, ?, ?, ?, ?)
                    ''', (loc, final_temp, time_cat, month, timestamp))
                    records_added += 1

    conn.commit()
    conn.close()
    print(f"Successfully seeded {records_added} records into {DB_NAME}!")
    print("Now run 'python predictor.py' and test the app!")

if __name__ == "__main__":
    seed_database()
