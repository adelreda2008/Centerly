# Centerly

> Work in progress: not yet built or tested.

Flutter (التطبيق) + Spring Boot REST API (السيرفر) + Firebase (Auth و Firestore).

## 1. Firebase
1. اعمل مشروع، وفعّل Authentication (Email/Password) و Firestore.
2. Project settings > Service accounts > Generate new private key.
3. سيب قواعد Firestore على production mode (مقفولة)؛ السيرفر بس اللي بيقرا ويكتب.

## 2. السيرفر (Java 17 + Maven)
    export GOOGLE_APPLICATION_CREDENTIALS=/path/key.json
    export QR_SECRET=اكتب-نص-عشوائي-طويل
    export GEMINI_API_KEY=المفتاح-من-Google-AI-Studio
    cd server && mvn spring-boot:run
(على ويندوز استخدم set بدل export)

## 3. التطبيق
    cd app
    flutter create .
    dart pub global activate flutterfire_cli
    flutterfire configure
    flutter pub get
    flutter run
- في android/app/src/main/AndroidManifest.xml ضيف android:usesCleartextTraffic="true" (للتجربة المحلية بس).
- لو طلب minSdk خليه 23.
- على موبايل حقيقي: flutter run --dart-define=API=http://IP-جهازك:8080/api
"# Centerly" 
