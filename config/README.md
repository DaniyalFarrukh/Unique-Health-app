# Lefu SDK config

Put `lefu.config` in this folder. It is git-ignored because this repo is public.

Get it from the Lefu Open Platform personal centre (https://uniquehealth.lefuenergy.com/unique-open-web/#/usermsg), or ask Abdullah.

Run the app with the AppSecret:

```
flutter run --dart-define=LEFU_APP_SECRET=<app secret>
```

Without the file or the secret, the app uses its own Bluetooth driver (`UniversalBleScaleDriver`) instead of the Lefu SDK.
