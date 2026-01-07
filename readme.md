# Homework 3: Application Telemetry with Azure Application Insights

## 1. Application URL
**Public URL:** https://homework-app-ic4s5.azurewebsites.net

## 2. Description of Collected Telemetry
The application is designed to be fully observable using **Azure Application Insights**. It collects telemetry from both the Backend (Python/Flask) and the Frontend (JavaScript).

We are collecting the following data points:
* **Request Telemetry:** Automatically tracks every HTTP request made to the server, including the path, response code (200, 400, 500), and execution duration.
* **Business Logic Logs (Traces):** The application manually logs specific events:
    * *Info:* When an item is successfully added to the database.
    * *Error:* When a database connection fails or input validation fails.
* **Custom Client-Side Events:** A custom event named `AddButtonClicked` is sent from the browser whenever a user attempts to add an item. This helps track user interaction separate from server performance.
* **Health Monitoring:** A dedicated `/health` endpoint returns a 200 OK status to verify the container is running and reachable.

## 3. How to Trigger an Error
To demonstrate error handling and logging capabilities:

1.  Navigate to the homepage.
2.  In the input field, type the word: **`error`** (case-insensitive).
3.  Click the **"Add Item"** button.
4.  **Result:** The application will reject the input, return an **HTTP 400 Bad Request**, and log a specific error message ("User triggered a TEST ERROR") to Application Insights.

## 4. KQL Queries for Analysis

requests
| project timestamp, name, resultCode, duration, success
| order by timestamp desc
| take 50

traces
| where message contains "Item" or message contains "TEST ERROR"
| project timestamp, severityLevel, message
| order by timestamp desc

## 5. The screenshots can be found in the main zip file.
