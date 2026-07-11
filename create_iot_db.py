import sqlite3
from datetime import datetime
import random

# Create the new iot.db database
conn = sqlite3.connect('iot.db')
cursor = conn.cursor()

# Create locations table
cursor.execute('''
    CREATE TABLE IF NOT EXISTS locations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL
    )
''')

# Create temperature_records table
cursor.execute('''
    CREATE TABLE IF NOT EXISTS temperature_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        location_name TEXT NOT NULL,
        temperature REAL NOT NULL,
        time_category TEXT NOT NULL,
        month INTEGER NOT NULL,
        timestamp TEXT NOT NULL,
        FOREIGN KEY (location_name) REFERENCES locations(name)
    )
''')

# Insert the new location names
locations = ['Fakülte', 'Orta Kafe']
for location in locations:
    cursor.execute('INSERT OR IGNORE INTO locations (name) VALUES (?)', (location,))

# Commit changes
conn.commit()

print("Database 'iot.db' created successfully!")
print(f"Locations added: {', '.join(locations)}")

# Verify the creation
cursor.execute("SELECT * FROM locations")
print("\nLocations in database:")
for row in cursor.fetchall():
    print(f"  ID: {row[0]}, Name: {row[1]}")

cursor.execute("SELECT COUNT(*) FROM temperature_records")
count = cursor.fetchone()[0]
print(f"\nTemperature records: {count}")

conn.close()
