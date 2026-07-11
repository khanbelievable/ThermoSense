import sqlite3

# Connect to the database
db_path = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db'
conn = sqlite3.connect(db_path)
cursor = conn.cursor()

# Set the database version to 2 (matching the Flutter app's expected version)
cursor.execute("PRAGMA user_version = 2")

# Verify the version was set
cursor.execute("PRAGMA user_version")
version = cursor.fetchone()[0]
print(f"Database version set to: {version}")

# Also create the saved_places table if it doesn't exist (needed by the app)
cursor.execute('''
    CREATE TABLE IF NOT EXISTS saved_places(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        latitude REAL,
        longitude REAL
    )
''')
print("Ensured saved_places table exists")

conn.commit()
conn.close()

print("\n✅ Database version fixed! The app should now work properly.")
