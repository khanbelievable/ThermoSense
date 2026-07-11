import sqlite3
import pandas as pd
from sklearn.neighbors import KNeighborsRegressor
from sklearn.preprocessing import LabelEncoder

db_path = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db'

# Load data
conn = sqlite3.connect(db_path)
df = pd.read_sql_query("SELECT * FROM temperature_records", conn)
conn.close()

print("=" * 80)
print("TESTING IMPROVED KNN MODEL (k=7)")
print("=" * 80)

# Train model with k=7
model = KNeighborsRegressor(n_neighbors=7)
le_location = LabelEncoder()
le_time = LabelEncoder()

X = df[['location_name', 'time_category', 'month']].copy()
y = df['temperature']

X['location_name'] = le_location.fit_transform(X['location_name'])
X['time_category'] = le_time.fit_transform(X['time_category'])

model.fit(X, y)

print(f"\nModel trained with {len(df)} records")
print(f"Locations: {list(le_location.classes_)}")
print(f"Time categories: {list(le_time.classes_)}")

# Test predictions for both locations
test_cases = [
    ('Fakülte', 'Afternoon', 12),
    ('Orta Kafe', 'Afternoon', 12),
    ('Fakülte', 'Morning', 12),
    ('Orta Kafe', 'Night', 12),
]

print("\n" + "=" * 80)
print("PREDICTIONS WITH k=7")
print("=" * 80)

for location, time_cat, month in test_cases:
    # Encode
    loc_enc = le_location.transform([location])[0]
    time_enc = le_time.transform([time_cat])[0]
    
    # Predict
    X_new = pd.DataFrame([[loc_enc, time_enc, month]], 
                        columns=['location_name', 'time_category', 'month'])
    prediction = model.predict(X_new)[0]
    
    # Get actual data for comparison
    actual_data = df[
        (df['location_name'] == location) &
        (df['time_category'] == time_cat) &
        (df['month'] == month)
    ]
    
    print(f"\n{location} - {time_cat} - Month {month}:")
    print(f"  Prediction: {prediction:.2f}°C")
    print(f"  Actual data: {len(actual_data)} records")
    if len(actual_data) > 0:
        print(f"  Actual range: {actual_data['temperature'].min():.2f}°C - {actual_data['temperature'].max():.2f}°C")
        print(f"  Actual average: {actual_data['temperature'].mean():.2f}°C")

print("\n" + "=" * 80)
print("CONCLUSION")
print("=" * 80)
print("With k=7, the model averages 7 nearest neighbors instead of 3.")
print("This provides more stable predictions that balance recent and historical data.")
