# Cookie and Local-Storage Policy — MaskChat

**Version:** 1.0
**Last revised:** 2026-05-19
**Effective date:** 2026-05-19

This Policy explains how the MaskChat Service uses cookies, localStorage, sessionStorage and similar technologies. It complements the Privacy Policy (`legal/privacy-policy.en.md`) and applies in accordance with ePrivacy Directive 2002/58/EC, GDPR Art. 7, Recital 30, UK PECR 2003, Art. 18(3) of Belarus Law No. 99-Z, and equivalent provisions.

## 1. What cookies are

A "cookie" is a small text file that a website stores on the user's device for later retrieval. `localStorage` and `sessionStorage` are two Web Storage API mechanisms that work in a similar way.

Below "cookies" is used as an umbrella term for all of the technologies described.

## 2. Categories of cookies used by the Service

The Service uses **only** first-party cookies. **No** third-party advertising or analytics cookies are used.

| Category | Purpose | Lifetime | Consent required? |
|---|---|---|---|
| Strictly necessary | Session maintenance, security (CSRF token), language preference, recording acceptance of the Terms and the Policy | Session — until the tab closes; language — 1 year; acceptance — 12 months | No (ePrivacy Art. 5(3) strictly-necessary exemption) |
| Functional | Persisting the selected "mood" during onboarding so the user does not have to re-enter it on reload | Up to 30 days | No (strictly tied to the service requested by the user) |
| Security and anti-abuse | Cloudflare cookies (`__cf_bm`, `cf_clearance`) to distinguish bot vs human | Up to 30 days | No (necessary for service protection) |
| Analytics (if active) | None as of the date of publication; if added in the future they will be anonymised and explicit opt-in | — | Yes |
| Advertising / cross-site | None used | — | — |

## 3. Cookie details

| Identifier | Category | Purpose | Lifetime | Attributes |
|---|---|---|---|---|
| `_session_id` | Strictly necessary | Rails session identifier (server-side lookup) | Session (until tab closure or 12 hours of inactivity) | HttpOnly, Secure, SameSite=Lax |
| `csrf_token` | Strictly necessary | CSRF protection | Session | HttpOnly, Secure, SameSite=Strict |
| `legal_locale` | Functional | Interface language and language of accepted legal documents | 1 year | Secure, SameSite=Lax |
| `legal_accept` | Strictly necessary | Versions of accepted Terms and Privacy Policy | 12 months | Secure, SameSite=Lax |
| `mood_pref` | Functional | Persisting the chosen mood for convenience | 30 days | Secure, SameSite=Lax |
| `__cf_bm` | Security | Cloudflare Bot Management | 30 minutes | HttpOnly, Secure, SameSite=None |
| `cf_clearance` | Security | Cloudflare anti-bot challenge clearance | 30 days | HttpOnly, Secure, SameSite=None |

The Service also uses `localStorage` to store:

- the "mobile optimisation" preference (optional, set by the user);
- a client-side draft buffer for plain-text messages not yet sent to the server; data is deleted on send or on logout.

`sessionStorage` is used for:

- holding active matchmaking parameters (mood + tags) until a match occurs;
- preserving chat scroll position across tab switches.

`localStorage` and `sessionStorage` data are not transmitted to the server and may be cleared by the user at any time via browser settings.

## 4. User consent

4.1. **Strictly necessary** and **functional** cookies listed in §2 and §3 are used on the basis of ePrivacy Art. 5(3) (strictly necessary exemption) and do not require separate consent. This is the baseline legal regime in the EU and the UK.

4.2. **Analytics, advertising, cross-site** cookies are not used at the time of publication. Should they be added in future Service versions, consent will be requested via a cookie banner offering category-level granular choice.

4.3. The User may at any time withdraw consent, clear cookies, or block them via browser settings. Disabling strictly necessary cookies may make the Service unusable.

## 5. Managing cookies on the user side

The user can manage cookies via their browser settings. Instructions:

- **Mozilla Firefox**: `https://support.mozilla.org/en-US/kb/cookies-information-websites-store-on-your-computer`;
- **Google Chrome**: `https://support.google.com/chrome/answer/95647`;
- **Microsoft Edge**: `https://support.microsoft.com/en-us/microsoft-edge`;
- **Apple Safari**: `https://support.apple.com/en-us/HT201265`;
- **Opera**: `https://help.opera.com/en/latest/web-preferences/`.

Most browsers offer "incognito" or "private browsing" mode in which cookies are deleted on session close.

## 6. Relationship with the Privacy Policy

Data collected via cookies is processed in accordance with the Privacy Policy `legal/privacy-policy.en.md`. In particular:

- the retention of data obtained via cookies does not exceed the periods in Privacy Policy §7;
- data-subject rights (access, deletion, etc.) apply to cookie-derived data to the extent such data can be linked to the user.

## 7. "Do Not Track" (DNT) / Global Privacy Control (GPC)

The Service honours the GPC signal: where present, any optional analytics and advertising cookies (if they are added in the future) are disabled for that user.

The "Do Not Track" (DNT) signal has no uniform standard of application and is not interpreted by the Service beyond what is described in §4.

## 8. Changes

Changes to this Policy are published in accordance with `legal/README.md` §"Process for updates". Material changes (adding a new cookie category or new third parties) take effect no earlier than 30 calendar days after notice to users.

## 9. Contacts

| Purpose | Address |
|---|---|
| Questions about cookies, data processing and exercise of rights | privacy@maskchat.app |

## ChangeLog

- **2026-05-19 v1.0** — first publication of the Cookie Policy; first-party cookies only; no analytics or advertising; GPC respected.
