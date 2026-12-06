# Setting up Google Drive backup

Do this once, in [Google Cloud Console](https://console.cloud.google.com/), signed in with **your** account. Type your password only on Google's own pages. No card should be needed for this.

The cash book uses the Google project named **AbulHassanDiary**. Its permission screen was not set up before the cash book (app name now: `Abul Hassan Apps`).

## Steps

1. **Google Auth Platform → Get started**: app name, your email, audience **External**.
2. **Branding**: home page and privacy policy links, and the authorised domain, then **Save**. Leave the logo empty (a logo needs Google's review).
   - Home page: `https://syedmsidsm.github.io/abul-hasan-cashbook-site/`
   - Privacy policy: `https://syedmsidsm.github.io/abul-hasan-cashbook-site/privacy.html`
   - Authorised domain: `syedmsidsm.github.io`
3. **Audience → Publish app**. It should say **In production**, so that any Google account can connect. While it says "Testing", only listed test users can, and the connection stops after about 7 days.
4. **Data access → Add or remove scopes → Manually add scopes** (the box at the bottom, not the Filter box): `https://www.googleapis.com/auth/drive.file`, then **Add to table**, **Update**, **Save**.
5. Search for **Google Drive API** and **Enable** it.
6. **Clients → Create client → Android**:
   - Name: `Cash Book (test key)`
   - Package name: `com.abulhasan.cashbook` (one "s" in "hasan")
   - SHA-1 (this PC's test key): `1D:85:80:6F:6C:F2:BD:8D:F5:AA:03:7C:51:2D:16:FF:8E:64:A6:F2`

## Try it

In Cash Book: **⋮ → Settings → Google Drive backup → Connect Google account**, then **Back up now**. The file appears in Drive, in the folder **Cash Book backups**. A new client can take a while to start working.

## The public pages

The two pages are in `site/`. The public copies are in the GitHub project `SyedMsidsm/abul-hasan-cashbook-site`. If the app's handling of information changes, update both.

## Later: the real app key

Before he enters real data, the app gets its own release key. Make a **second** Android client with the same package name and the release key's SHA-1. Moving to that key means removing the app once, which erases its data: back up first.
