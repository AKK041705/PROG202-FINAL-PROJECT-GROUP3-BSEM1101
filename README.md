# 🇸🇱 Salone Transport Hub

### A Smart, Community-Focused Transportation Platform for Sierra Leone

[![Flutter](https://img.shields.io/badge/Flutter-Mobile%20App-blue?logo=flutter)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-Language-0175C2?logo=dart)](https://dart.dev/)
[![Supabase](https://img.shields.io/badge/Backend-Supabase-3ECF8E?logo=supabase)](https://supabase.com/)
[![PostgreSQL](https://img.shields.io/badge/Database-PostgreSQL-4169E1?logo=postgresql)](https://www.postgresql.org/)
[![Academic Project](https://img.shields.io/badge/Project-Academic-orange)]()

**Salone Transport Hub** is a Flutter-based mobile transportation application designed to improve how passengers and drivers connect in Sierra Leone. The platform brings ride requests, driver acceptance, trip coordination, fare information, payment recording, and administrative management into a single application.

The project explores how mobile technology can support local transportation services, including Okada, Kekeh, Taxi, Poda-Poda, and Bus transportation.

---

## 📑 Table of Contents

- [Overview](#-overview)
- [Problem Statement](#-problem-statement)
- [Project Objectives](#-project-objectives)
- [Key Features](#-key-features)
- [Application Screenshots](#-application-screenshots)
- [User Roles](#-user-roles)
- [Technology Stack](#-technology-stack)
- [System Architecture](#-system-architecture)
- [Project Structure](#-project-structure)
- [Getting Started](#-getting-started)
- [Environment Configuration](#-environment-configuration)
- [Database and Supabase](#-database-and-supabase)
- [Running the Application](#-running-the-application)
- [Testing](#-testing)
- [Building for Android](#-building-for-android)
- [Security Considerations](#-security-considerations)
- [Limitations](#-limitations)
- [Future Improvements](#-future-improvements)
- [Academic Information](#-academic-information)
- [Contributors](#-contributors)
- [Repositories](#-repositories)

---

## 🚀 Overview

Transportation is an essential part of everyday life in Sierra Leone. Passengers often need to locate available drivers, communicate pickup and destination details, understand fares, and coordinate their journeys.

Salone Transport Hub aims to provide a centralized mobile experience where passengers can request transportation and drivers can manage incoming ride requests.

The application incorporates role-based experiences, backend integration, trip coordination, payment recording, notifications, and administrative functionality.

It is developed as an academic software engineering project using Flutter and Supabase.

---

## 🎯 Problem Statement

Traditional transportation coordination can involve uncertainty around driver availability, fare expectations, pickup arrangements, and trip communication.

Passengers and drivers may rely on informal communication methods that can make coordination difficult.

This project investigates how a mobile application can improve transportation coordination by providing:

- A centralized platform for ride requests.
- Better visibility into transportation options.
- Structured communication of trip details.
- Driver and passenger trip coordination.
- Payment recording and confirmation.
- Administrative oversight.

---

## 🎯 Project Objectives

The main objectives of Salone Transport Hub are to:

1. Develop a cross-platform mobile transportation application using Flutter.
2. Provide passenger functionality for requesting rides.
3. Enable drivers to receive and manage ride requests.
4. Support transportation options relevant to Sierra Leone.
5. Integrate Supabase for backend services and database operations.
6. Implement authentication and role-aware application experiences.
7. Support trip tracking and trip status coordination.
8. Provide payment recording and confirmation workflows.
9. Implement administrative functionality for account oversight.
10. Demonstrate secure database access using PostgreSQL and Row Level Security.

---

## ✨ Key Features

### Passenger Features

- Passenger account and profile functionality.
- Ride request creation.
- Pickup and destination selection.
- Transportation mode selection.
- Seat count selection where applicable.
- Fare information.
- Ride request status tracking.
- Driver and trip coordination.
- Payment recording.
- Payment confirmation and receipt access.
- In-app notifications.

### Driver Features

- Driver account functionality.
- Incoming ride request management.
- Ride acceptance.
- Trip information and reference codes.
- Pickup and passenger coordination.
- Trip status management.
- Payment confirmation workflow.
- Driver availability and account status management.

### Administrative Features

- Administrative dashboard.
- Driver account oversight.
- Driver suspension and reinstatement functionality.
- Account status management.
- Audit log inspection.
- Administrative activity visibility.

### Backend Features

- Supabase authentication integration.
- PostgreSQL database.
- Row Level Security policies.
- Database functions and triggers.
- Payment records.
- Notification records.
- Audit-related functionality.

---

## 📸 Application Screenshots

The following screenshots demonstrate the principal passenger, driver, payment, and administrative workflows.

Create a folder named `screenshots` in the project root and place the corresponding images inside it.

### 1. Passenger Requests a Ride

Displays the passenger's pickup location, destination, transportation mode, seat count, and fare before submitting a request.

![Passenger Request](screenshots_supabase/01_passenger_request.png)

### 2. Driver Accepts a Request

Shows the matching trip information and trip reference code on the driver's interface, with the Accept action visible.

![Driver Acceptance](screenshots_supabase/02_driver_acceptance.png)

### 3. Passenger Tracks the Driver

Demonstrates the passenger's trip screen displaying the driver's recently shared position.

![Passenger Tracking Driver](screenshots_supabase/03_passenger_tracks_driver.png)

### 4. Driver Tracks the Passenger

Displays the passenger's shared pickup location on the driver's map interface.

![Driver Tracking Passenger](screenshots_supabase/04_driver_tracks_passenger.png)

### 5. Passenger Records Payment

Shows the completed trip's payment recording interface, including the fare and available payment methods.

![Passenger Records Payment](screenshots_supabase/05_passenger_records_payment.png)

### 6. Driver Confirms Payment

Displays the driver's payment confirmation interface before confirming that payment has been received.

![Driver Confirms Payment](screenshots_supabase/06_driver_confirms_payment.png)

### 7. Passenger Receives Confirmation

Shows the payment confirmation notification in the passenger's in-app inbox.

![Payment Confirmation Notification](screenshots_supabase/07_payment_confirmation_notification.png)

### 8. Passenger Opens the Receipt

Displays the confirmed payment amount, payment method, and trip reference.

![Passenger Payment Receipt](screenshots_supabase/08_passenger_payment_receipt.png)

### 9. Admin Manages Driver Access

Shows an administrator suspending a test driver and the resulting account status. The driver should subsequently be reinstated after testing.

![Admin Driver Management](screenshots_supabase/09_admin_driver_management.png)

### 10. Admin Inspects an Audit Event

Displays an audit event detail screen with the action, timestamp, affected record, and actor or changed values where available.

![Admin Audit Event](screenshots_supabase/10_admin_audit_event.png)

> **Screenshot note:** Replace these image references with actual screenshots captured from the running application. Do not include real users' sensitive information, access tokens, passwords, or private personal data.

---

## 👥 User Roles

The application supports role-oriented functionality for the following user categories.

### Passenger

Passengers can explore transportation options, create ride requests, coordinate trips, and record payments.

### Driver

Drivers can manage incoming requests, accept trips, coordinate pickups, and confirm payment receipt.

### Administrator

Administrators can oversee driver access and inspect available administrative audit information.

---

## 🛠 Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform mobile application development |
| Dart | Application programming language |
| Supabase | Backend services and application integration |
| PostgreSQL | Relational database |
| Supabase Auth | Authentication integration |
| Row Level Security | Database access control |
| Git | Version control |
| Android SDK | Android development and APK generation |

---

## 🏗 System Architecture

The application follows a mobile-client and backend-service architecture.

```text
             ┌────────────────────────┐
             │      Flutter App      │
             │                        │
             │ Passenger / Driver /   │
             │ Administrator         │
             └───────────┬────────────┘
                         │
                         │ Supabase Client
                         │
             ┌───────────▼────────────┐
             │       Supabase        │
             │                       │
             │ Authentication        │
             │ Database API          │
             │ Backend Functions     │
             └───────────┬───────────┘
                         │
             ┌───────────▼────────────┐
             │     PostgreSQL        │
             │                       │
             │ Profiles              │
             │ Transport Requests    │
             │ Payments              │
             │ Notifications         │
             │ Reviews               │
             │ Audit Logs            │
             │ Trip Positions        │
             └───────────────────────┘
```

The Flutter application communicates with Supabase for supported backend operations. PostgreSQL stores application data and enforces configured database access policies.

---

## 📂 Project Structure

The project is organized around Flutter application code and supporting database scripts.

A representative structure is shown below:

```text
PROG202-FINAL-PROJECT-GROUP3-BSEM1101/
│
├── android/
├── ios/
├── lib/
│   ├── main.dart
│   ├── screens/
│   ├── widgets/
│   ├── services/
│   └── ...
│
├── database/
│   ├── SQL migration scripts
│   └── Database verification scripts
│
├── test/
│
├── screenshots/
│   ├── 01_passenger_request.png
│   ├── 02_driver_acceptance.png
│   ├── 03_passenger_tracks_driver.png
│   ├── 04_driver_tracks_passenger.png
│   ├── 05_passenger_records_payment.png
│   ├── 06_driver_confirms_payment.png
│   ├── 07_payment_confirmation_notification.png
│   ├── 08_passenger_payment_receipt.png
│   ├── 09_admin_driver_management.png
│   └── 10_admin_audit_event.png
│
├── pubspec.yaml
├── pubspec.lock
├── README.md
└── ...
```

> The structure above is representative. Some directories and files may differ depending on the current project revision.

---

## ⚙️ Getting Started

### Prerequisites

Install the following tools:

- Flutter SDK
- Dart SDK (included with Flutter)
- Android Studio
- Android SDK
- Git
- A configured Supabase project

Flutter installation instructions:

https://docs.flutter.dev/get-started/install

### Clone the Repository

```bash
git clone https://github.com/AKK041705/salone-transport-hub.git
```

Navigate into the project directory:

```bash
cd salone-transport-hub
```

If working with the Assignment 2 repository instead, clone:

```bash
git clone https://github.com/AKK041705/PROG202-ASSIGNMENT2-GROUP3-BSEM1101.git
```

Navigate into the cloned project directory.

### Install Dependencies

```bash
flutter pub get
```

---

## 🔐 Environment Configuration

The application uses Supabase configuration values.

Configure the project URL and publishable key when running the application.

Example:

```bash
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Replace the placeholders with your own Supabase project configuration.

### Important

- Never commit Supabase service-role keys.
- Never embed privileged backend secrets in a Flutter application.
- Use Row Level Security and appropriate policies to protect user data.
- Do not publish private credentials in screenshots or documentation.

---

## 🗄 Database and Supabase

Supabase provides backend functionality and PostgreSQL database services for the application.

The database includes application entities such as:

- Profiles
- Transport requests
- Payments
- Notifications
- Reviews
- Fare information
- Trip positions
- Audit logs

Database scripts are located in the `database/` directory.

### Applying Database Changes

Before applying database migrations:

1. Review the SQL script.
2. Confirm the target Supabase project.
3. Back up important database information.
4. Check dependencies and existing constraints.
5. Apply the migration in a controlled environment.
6. Verify the resulting tables, policies, functions, and triggers.

Do not blindly execute migration scripts against a production database.

---

## ▶️ Running the Application

After installing dependencies and configuring Supabase:

```bash
flutter run
```

To list connected devices:

```bash
flutter devices
```

To run on a particular device:

```bash
flutter run -d DEVICE_ID
```

Replace `DEVICE_ID` with the identifier displayed by Flutter.

---

## 🧪 Testing

Run Flutter static analysis:

```bash
flutter analyze
```

Run automated tests:

```bash
flutter test
```

These commands help identify code issues and verify application test cases.

---

## 📱 Building for Android

To build a release APK:

```bash
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The generated APK is typically located at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

The APK can be transferred to a compatible Android device for installation and testing.

---

## 🔒 Security Considerations

Security is an important part of the project.

The application and backend should:

- Enforce appropriate authentication.
- Restrict database access using Row Level Security.
- Validate user access to trip and payment records.
- Protect administrative operations.
- Avoid exposing privileged keys in client applications.
- Avoid storing unnecessary sensitive information.
- Verify database policies and functions before deployment.

Client-side role checks should not be treated as a substitute for backend authorization.

---

## ⚠️ Limitations

Salone Transport Hub is an academic project and prototype.

Depending on the configured environment and implementation, certain capabilities may be limited:

- Payment methods may represent recording or demonstration workflows rather than direct integration with payment providers.
- Fare information may be indicative and should not be treated as guaranteed live pricing.
- Location and trip-position functionality depends on device permissions and the configured backend implementation.
- Production deployment would require further testing, security review, monitoring, and operational configuration.
- Availability of notifications and real-time updates depends on the implemented Supabase services and application configuration.

The application should not be represented as a fully deployed commercial transportation service.

---

## 🔮 Future Improvements

Potential future improvements include:

- Integration with licensed mobile-money payment providers.
- More comprehensive live location tracking.
- Improved trip matching and dispatch.
- Expanded transportation route coverage.
- Enhanced driver verification.
- More detailed analytics and reporting.
- Improved accessibility and localization.
- Production monitoring and performance optimization.
- Additional automated integration tests.
- Deployment infrastructure for production use.

---

## 🎓 Academic Information

| Field | Details |
|---|---|
| Institution | Limkokwing University of Creative Technology |
| Campus | Sierra Leone Campus |
| Course | PROG 202 – Software Engineering |
| Assignment | Assignment 2 – Flutter Mobile Application |
| Project | Salone Transport Hub |
| Group | Group 3 |
| Examiner | Santigie Foday Kamara |

---

## 👨‍💻 Contributors

### Group 3

| No. | Name | Student ID |
|---:|---|---|
| 1 | Sabrina Kandeh | 905005613 |
| 2 | Ibrahim E. Sesay | 905005354 |
| 3 | Michael H. Coker | 905005247 |
| 4 | Desmond Hinga Kutubu-Koroma | 905005702 |
| 5 | Abdul Karim Koroma | 905005267 |

---

## 🔗 Repositories

### Assignment 1

https://github.com/AKK041705/salone-transport-hub.git

### Assignment 2

https://github.com/AKK041705/PROG202-ASSIGNMENT2-GROUP3-BSEM1101

---

## 🇸🇱 Salone Transport Hub

**Connecting passengers and drivers through technology.**

Developed as a Flutter and Supabase academic software engineering project.