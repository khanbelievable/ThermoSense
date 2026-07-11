import sqlite3

conn = sqlite3.connect('iot.db')
cursor = conn.cursor()

print("=" * 60)
print("IOT.DB DATABASE STRUCTURE")
print("=" * 60)

# Show all tables
cursor.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = cursor.fetchall()
print("\nTables:", [t[0] for t in tables])

# Show locations schema
print("\n--- LOCATIONS TABLE SCHEMA ---")
cursor.execute("PRAGMA table_info(locations)")
for row in cursor.fetchall():
    print(f"  {row[1]} ({row[2]})")

# Show temperature_records schema
print("\n--- TEMPERATURE_RECORDS TABLE SCHEMA ---")
cursor.execute("PRAGMA table_info(temperature_records)")
for row in cursor.fetchall():
    print(f"  {row[1]} ({row[2]})")

# Show location data
print("\n--- LOCATION DATA ---")
cursor.execute("SELECT * FROM locations")
for row in cursor.fetchall():
    print(f"  ID: {row[0]}, Name: {row[1]}")

# Show record count
cursor.execute("SELECT COUNT(*) FROM temperature_records")
count = cursor.fetchone()[0]
print(f"\n--- TEMPERATURE RECORDS ---")
print(f"  Total records: {count}")

conn.close()
print("\n" + "=" * 60)
