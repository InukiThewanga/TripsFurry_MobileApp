
# Furry Trips Test - User Manual

## Overview
Furry Trips Test is a cross-platform ride-hailing app built with Flutter. It supports both drivers and passengers, providing real-time location, ride management, and Firebase integration for authentication and data storage.

---

## Features
- **User Authentication:** Register, login, and logout using Firebase Auth.
- **Role-Based Navigation:** Users are identified as drivers or passengers and see different home screens.
- **Ride Request & Management:** Passengers request rides; drivers accept, start, and complete rides.
- **Location Services:** Real-time location tracking and map display using Google Maps and Geolocator.
- **Profile & Drawer:** View/edit profile, access trip history, and navigate via a drawer menu.
- **Rating System:** Passengers can rate drivers after rides.

---

## Installation
1. Install [Flutter](https://docs.flutter.dev/get-started/install).
2. Clone this repository and run `flutter pub get`.
3. Configure Firebase for your platforms (Android/iOS/Web) using the provided `google-services.json` and platform-specific setup.
4. Run the app with `flutter run`.

---

## How the System Works

### 1. Authentication & Role Selection
- On launch, the app checks if a user is logged in (Splash Screen).
- If not, the user is prompted to register or log in.
- After login, the system fetches the user's role (driver or passenger) and navigates to the appropriate home screen.

### 2. Passenger Workflow
**a. Requesting a Ride:**
	- Passenger sets pickup and drop-off locations using the map or manual entry.
	- Selects vehicle type and requests a ride.
	- The system creates a ride request in Firestore and starts listening for driver responses.

**b. Ride Progress:**
	- Once a driver accepts, the passenger sees the driver's location and status updates (accepted, arrived, started, completed).
	- Real-time location tracking and route updates are shown on the map.
	- Passengers can chat with drivers once the ride is accepted.

**c. Completion & Rating:**
	- After the ride is completed, the passenger is prompted to rate the driver.
	- Trip history is saved and accessible via the drawer menu.

### 3. Driver Workflow
**a. Accepting Rides:**
	- Drivers see incoming ride requests on their home tab.
	- They can accept, arrive, start, and complete rides, updating the ride status in Firestore.

**b. Ride Management:**
	- Driver location is tracked and shared with the passenger.
	- Drivers can chat with passengers during the ride.
	- Earnings, ratings, and trip history are accessible via tabs and drawer.

### 4. Real-Time Updates
- The app uses Firestore listeners and Geolocator streams for live updates of ride status and locations.
- Both driver and passenger UIs update automatically as the ride progresses.

### 5. Data Flow
- All user, ride, and chat data is stored in Firebase Firestore.
- Authentication is managed by Firebase Auth.
- Location and map data is handled by Google Maps and Geolocator plugins.

### 6. Error Handling
- The app provides feedback via toasts and dialogs for errors (e.g., failed requests, permission issues).
- If a plugin or service fails, the user is notified and guided to resolve the issue.

---

## Usage

### For Passengers
1. **Register/Login:** Create an account or log in.
2. **Request a Ride:** Set your pickup location on the map or enter coordinates manually. Request a ride and track your driver in real-time.
3. **Rate Driver:** After the ride, rate your driver.

### For Drivers
1. **Register/Login:** Create an account or log in as a driver.
2. **Accept Rides:** View incoming ride requests, accept, arrive, start, and complete rides. Update ride status as you progress.

### Common Navigation
- Use the drawer menu to access your profile, trip history, and logout.
- Switch between tabs for home, ride requests, and other features.

---

## Troubleshooting
- **Firebase Errors:** Ensure your Firebase configuration files are correct and dependencies are installed.
- **Location Issues:** Grant location permissions on your device.
- **Plugin Errors:** If a plugin fails to register, check your `pubspec.yaml` and platform setup.

---

## Platform Support
- Android, iOS, Web, Windows, Mac, Linux.
- Some features may vary by platform.

---

## Data & Security
- All user and ride data is stored securely in Firebase Firestore.
- Authentication is handled by Firebase Auth.

---

## Contact & Support
For further help, refer to this manual or contact the developer.
