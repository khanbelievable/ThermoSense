import sqlite3
import pandas as pd

db_path = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db'
conn = sqlite3.connect(db_path)

# Get current month and time (December, Afternoon based on current time 13:47)
current_month = 12
current_time = 'Afternoon'

print("=" * 80)
print("ANALYSIS: Why ML predictions changed unexpectedly")
print("=" * 80)

# Check Fakülte data for December Afternoon
print("\n--- FAKÜLTE - December Afternoon Records ---")
query = """
SELECT temperature, timestamp 
FROM temperature_records 
WHERE location_name = 'Fakülte' AND month = 12 AND time_category = 'Afternoon'
ORDER BY timestamp DESC
"""
df_fakulte = pd.read_sql_query(query, conn)
print(f"Total records: {len(df_fakulte)}")
print(df_fakulte.to_string(index=False))
print(f"\nAverage temperature: {df_fakulte['temperature'].mean():.2f}°C")
print(f"Min: {df_fakulte['temperature'].min():.2f}°C, Max: {df_fakulte['temperature'].max():.2f}°C")

# Check Orta Kafe data for December Afternoon
print("\n--- ORTA KAFE - December Afternoon Records ---")
query = """
SELECT temperature, timestamp 
FROM temperature_records 
WHERE location_name = 'Orta Kafe' AND month = 12 AND time_category = 'Afternoon'
ORDER BY timestamp DESC
"""
df_orta = pd.read_sql_query(query, conn)
print(f"Total records: {len(df_orta)}")
print(df_orta.to_string(index=False))
print(f"\nAverage temperature: {df_orta['temperature'].mean():.2f}°C")
print(f"Min: {df_orta['temperature'].min():.2f}°C, Max: {df_orta['temperature'].max():.2f}°C")

# Simulate KNN prediction (k=3)
print("\n" + "=" * 80)
print("KNN MODEL BEHAVIOR (k=3)")
print("=" * 80)

print("\nFor Fakülte December Afternoon:")
if len(df_fakulte) >= 3:
    top_3 = df_fakulte.head(3)
    print("The 3 nearest neighbors (most recent records):")
    print(top_3.to_string(index=False))
    print(f"\nKNN Prediction (average of 3 nearest): {top_3['temperature'].mean():.2f}°C")
else:
    print(f"Only {len(df_fakulte)} records - not enough for k=3")

print("\nFor Orta Kafe December Afternoon:")
if len(df_orta) >= 3:
    top_3 = df_orta.head(3)
    print("The 3 nearest neighbors (most recent records):")
    print(top_3.to_string(index=False))
    print(f"\nKNN Prediction (average of 3 nearest): {top_3['temperature'].mean():.2f}°C")
else:
    print(f"Only {len(df_orta)} records - not enough for k=3")

conn.close()

print("\n" + "=" * 80)
print("CONCLUSION")
print("=" * 80)
print("KNN with k=3 takes the average of the 3 most similar records.")
print("When you add a 21°C record, it becomes one of the 3 nearest neighbors,")
print("strongly influencing the prediction.")
