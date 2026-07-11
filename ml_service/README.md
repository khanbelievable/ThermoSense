# KNN Temperature Prediction Service

This is a Flask-based service that uses a K-Nearest Neighbors (KNN) algorithm to predict temperatures at specific locations based on historical data stored in a SQLite database.

## Setup Instructions

1.  **Install Python**: Ensure you have Python 3.8+ installed.
2.  **Create Virtual Environment**:
    ```powershell
    python -m venv venv
    ```
3.  **Activate Environment**:
    ```powershell
    .\venv\Scripts\activate
    ```
4.  **Install Dependencies**:
    ```bash
    pip install -r requirements.txt
    ```
3.  **Database Path**: 
    The script looks for `sensor_data.db`. By default, Flutter stores this in the application's local data folder.
    Update the `DB_NAME` variable in `predictor.py` with the absolute path to your database if it's not in the same folder.
    
    *Typical Windows Path:*
    `C:\Users\<YourUser>\AppData\Local\akilli_kombin_onerisi\sensor_data.db`

4.  **Run the Service**:
    ```bash
    python predictor.py
    ```
    The service will start on `http://127.0.0.1:5000`.

## API Usage

### Predict Temperature
**Endpoint**: `POST /predict`
**Body**:
```json
{
  "location": "Fakülte Kantin",
  "time_category": "Afternoon",
  "month": 12
}
```
**Response**:
```json
{
  "prediction": 22.5,
  "status": "success"
}
```
