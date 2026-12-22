# Stop Veyra on Ubuntu

The social app uses the Flutter web host, Android app and the hosted Supabase project.

```bash
./tool/stop_web.sh
./tool/stop_mobile.sh
./tool/stop_all.sh
```

Add `--dry-run` to preview actions. Add `-s ANDROID_SERIAL` to select an authorized Android device. These commands stop local app processes and leave hosted Supabase untouched.
