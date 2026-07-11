import sqlite3

db_path = r'C:\Users\KAAN\Desktop\Ders2025\IoT\Proje\iot_mobile_app\.dart_tool\sqflite_common_ffi\databases\iot.db'
conn = sqlite3.connect(db_path)
cursor = conn.cursor()

cursor.execute('PRAGMA user_version')
version = cursor.fetchone()[0]
print(f'Database version: {version}')

cursor.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [row[0] for row in cursor.fetchall()]
print(f'Tables: {tables}')

cursor.execute('SELECT COUNT(*) FROM temperature_records')
count = cursor.fetchone()[0]
print(f'Temperature records: {count}')

conn.close()

if version == 2 and 'temperature_records' in tables and 'saved_places' in tables:
    print('\nDatabase is properly configured!')
else:
    print('\nWarning: Database may have issues')
