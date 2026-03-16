# PFA2 Bucket Rename: invoice-scanner → my-project-invoices

## [ ] Step 1: Update backend/.env
```
FIREBASE_STORAGE_BUCKET=my-project-invoices
```

## [ ] Step 2: Regenerate Flutter Firebase config
```
cd mobile-app
flutterfire configure
```

## [ ] Step 3: Verify backend init
```
cd backend
python -c "from app.firebase_config import FirebaseConfig; FirebaseConfig.initialize(); print('Bucket:', FirebaseConfig.get_storage_bucket().name)"
```

## [ ] Step 4: Test mobile upload (hot restart app)

## [ ] Step 5: Update Firebase Console security rules for new bucket if needed

**Status: Changes reverted - ready for new instructions**
