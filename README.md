
# Centerly

Centerly is a tutoring-center app. The center shows a rotating QR code for attendance, students check in by scanning it, and parents see attendance and grades in the same app.

## Features

- Center: a signed QR code that rotates every 10 seconds, check-in and check-out modes, and CSV import for students and grades.
- Student: scan to check in or out, grades grouped by subject, and a study assistant that explains an uploaded PDF in Egyptian Arabic.
- Parent: links once with the child's code and phone number, then sees today's arrival and departure, the attendance history, and grades per subject.

## Stack

Flutter · Spring Boot 3 / Java 17 · Firebase Authentication and Firestore (Admin SDK) · Google Gemini API

## Run it

Server: needs a Firebase service-account JSON and these environment variables:

QR_SECRET, GEMINI_API_KEY, GEMINI_MODEL

then mvn spring-boot:run on port 8080.

App:

flutter pub get
flutter create . --platforms=web
flutter run -d chrome --dart-define=API=http://localhost:8080/api

lib/firebase_options.dart is generated for your own Firebase project with flutterfire configure. Add a Web app in the Firebase Console before running on the web.

## Status

Built during Cosmo Hacks 2026 (December 19, 2026 to January 18, 2027). Working today: attendance by QR, CSV import, grades, the parent view and the PDF assistant. Not built yet: a teacher role, exam generation, and push notifications.
