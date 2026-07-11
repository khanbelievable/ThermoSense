import sqlite3
import pandas as pd

DB_PATH = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\sensor_data.db'

conn = sqlite3.connect(DB_PATH)

print("=" * 80)
print("ALL TEMPERATURE RECORDS (Most Recent First)")
print("=" * 80)
df = pd.read_sql_query("""
    SELECT location_name, temperature, time_category, month, timestamp 
    FROM temperature_records 
    ORDER BY timestamp DESC
""", conn)
print(df.to_string(index=False))

print("\n" + "=" * 80)
print("SUMMARY BY LOCATION")
print("=" * 80)
summary = pd.read_sql_query("""
    SELECT 
        location_name,
        COUNT(*) as record_count,
        AVG(temperature) as avg_temp,
        MIN(temperature) as min_temp,
        MAX(temperature) as max_temp
    FROM temperature_records 
    GROUP BY location_name
""", conn)
print(summary.to_string(index=False))

print("\n" + "=" * 80)
print("RECORDS FOR CURRENT MONTH (December = 12) & Afternoon")
print("=" * 80)
current = pd.read_sql_query("""
    SELECT location_name, temperature, timestamp
    FROM temperature_records 
    WHERE month = 12 AND time_category = 'Afternoon'
    ORDER BY timestamp DESC
""", conn)
print(current.to_string(index=False))

conn.close()

print("\n" + "=" * 80)
print("ANALYSIS:")
print("If you see many old records with low temps, that explains why")
print("predictions are still low. Keep pressing 'I'm here' to add more")
print("current temperature data, and the predictions will improve!")
print("=" * 80)
