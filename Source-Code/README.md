# Source-Code/

The Flutter application lives here. All `flutter` commands run from this folder.

```powershell
cd Source-Code
flutter pub get
flutter run -d chrome --web-port=8080
flutter run            # Android device / emulator
flutter build apk --release
```

## Audit log

Edits and deletions to crops, seeds, lots, stock movements, suppliers, and storage
locations are recorded in the local database. Open **Settings → Audit Log** to review
the change time and the complete old and new record values. Deletions retain the old
values; new records are not logged.

## Starting a new project here

If this folder is empty, scaffold the app in place:

```powershell
flutter create . --project-name <your_app> --org com.example --platforms=android,web
```

