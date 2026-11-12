# Merge Blast website (GitHub Pages)

Three files, served free by GitHub Pages:

| File | Used for |
|---|---|
| `index.html` | "Developer website" in the Play Store listing |
| `privacy-policy.html` | "Privacy policy URL" in Play Console (required because the app shows ads) |
| `app-ads.txt` | Lets advertisers verify your ad inventory (AdMob) |

## Before publishing

1. Replace every `[CONTACT_EMAIL]` in `index.html` and `privacy-policy.html` with the
   email address players should contact (it appears publicly).
2. After you create your AdMob account, replace `pub-XXXXXXXXXXXXXXXX` in `app-ads.txt`
   with your publisher ID.

## Publish on GitHub Pages

`app-ads.txt` must sit at the **root** of the domain, so use a *user site*:

1. On GitHub, create a public repository named exactly `<your-github-username>.github.io`.
2. Upload `index.html`, `privacy-policy.html` and `app-ads.txt` to the root of that repository.
3. Repository → Settings → Pages → Source: "Deploy from a branch", branch `main`, folder `/ (root)`.
4. After a minute your site is live:
   - Developer website: `https://<your-github-username>.github.io/`
   - Privacy policy: `https://<your-github-username>.github.io/privacy-policy.html`
   - app-ads.txt: `https://<your-github-username>.github.io/app-ads.txt`
5. Use the first two URLs in Play Console. AdMob finds `app-ads.txt` from the developer
   website in your store listing (it can take up to 24 hours to verify).
