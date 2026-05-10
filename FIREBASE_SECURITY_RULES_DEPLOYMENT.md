# Firebase Security Rules Deployment Guide

This document provides instructions for deploying the Firebase Security Rules for the backup system.

## Files Created

1. **firestore.rules** - Security rules for Firestore database
2. **storage.rules** - Security rules for Firebase Storage

## Deployment Options

### Option 1: Using Firebase Console (Recommended for Quick Setup)

#### Firestore Rules

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Navigate to **Firestore Database** → **Rules**
4. Copy the contents of `firestore.rules` file
5. Paste into the rules editor
6. Click **Publish**

#### Storage Rules

1. In Firebase Console, navigate to **Storage** → **Rules**
2. Copy the contents of `storage.rules` file
3. Paste into the rules editor
4. Click **Publish**

### Option 2: Using Firebase CLI (Recommended for Production)

#### Prerequisites

Install Firebase CLI if not already installed:
```bash
npm install -g firebase-tools
```

#### Initialize Firebase (First Time Only)

```bash
firebase login
firebase init
```

Select:
- Firestore
- Storage

This will create `firebase.json` configuration file.

#### Deploy Rules

Deploy both Firestore and Storage rules:
```bash
firebase deploy --only firestore:rules,storage:rules
```

Or deploy individually:
```bash
# Deploy only Firestore rules
firebase deploy --only firestore:rules

# Deploy only Storage rules
firebase deploy --only storage:rules
```

## Security Rules Overview

### Firestore Rules

The Firestore rules ensure:
- Users can only read/write their own backup data
- Authentication is required for all operations
- Data is organized under `user_backups/{userId}/`
- Subcollections (projects, tasks, annotations, preferences) are protected

### Storage Rules

The Storage rules ensure:
- Users can only access their own photos
- Authentication is required for all operations
- File size limit: 10MB per file
- Only image files are allowed (image/*)
- Photos are stored under `users/{userId}/photos/`

## Testing Rules

After deployment, test the rules:

1. **Test in Firebase Console**:
   - Go to Firestore/Storage Rules tab
   - Click on "Rules Playground"
   - Test read/write operations with different user IDs

2. **Test in Application**:
   - Try to backup data while authenticated
   - Try to access another user's data (should fail)
   - Try to upload non-image files to Storage (should fail)
   - Try to upload files larger than 10MB (should fail)

## Troubleshooting

### Common Issues

1. **Permission Denied Errors**:
   - Ensure user is authenticated with Firebase Auth
   - Check that userId in path matches authenticated user's UID
   - Verify rules are published

2. **File Upload Fails**:
   - Check file size (must be < 10MB)
   - Verify file is an image type
   - Ensure user is authenticated

3. **Rules Not Taking Effect**:
   - Wait a few seconds after publishing
   - Clear browser cache
   - Check Firebase Console for rule syntax errors

## Security Best Practices

1. **Never disable authentication checks** in production
2. **Always validate user ownership** of data
3. **Set appropriate file size limits** to prevent abuse
4. **Restrict file types** to only what's needed
5. **Monitor Firebase Console** for suspicious activity
6. **Review rules regularly** as requirements change

## Additional Resources

- [Firestore Security Rules Documentation](https://firebase.google.com/docs/firestore/security/get-started)
- [Storage Security Rules Documentation](https://firebase.google.com/docs/storage/security)
- [Firebase CLI Documentation](https://firebase.google.com/docs/cli)
