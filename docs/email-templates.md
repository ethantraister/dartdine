# Sign-in email

Paste into Supabase → Authentication → Emails → Templates. The code comes from the **Magic Link** template (Supabase's email codes share it); a brand-new account can get **Confirm signup** instead, so set both to the same text.

SMTP (Authentication → Emails → SMTP settings), once Resend has verified dartdine.com:

| Setting | Value |
|---|---|
| Host | `smtp.resend.com` |
| Port | `465` |
| Username | `resend` |
| Password | a Resend API key with sending access for dartdine.com only (paste it there, nowhere else) |
| Sender email | `codes@dartdine.com` (no inbox needed; the email points people to support) |
| Sender name | `Dart Dine` |

## Subject (both templates)

```
{{ .Token }} is your Dart Dine code
```

The code in the subject shows in the phone's notification, so people can read it without opening the email.

## Body (both templates)

```html
<div style="font-family: -apple-system, Helvetica, Arial, sans-serif; color: #1d1d1f; max-width: 480px;">
  <p style="font-size: 16px; margin: 0 0 8px;">Your Dart Dine sign-in code:</p>
  <p style="font-size: 34px; font-weight: 700; letter-spacing: 6px; color: #00693E; margin: 0 0 16px;">{{ .Token }}</p>
  <p style="font-size: 14px; color: #5c5c60; margin: 0 0 16px;">Type it into the app to sign in. If you didn't ask for it, you can ignore this email.</p>
  <p style="font-size: 14px; color: #5c5c60; margin: 0;">Dart Dine · <a href="https://dartdine.com/support" style="color: #00693E;">Help</a></p>
</div>
```
