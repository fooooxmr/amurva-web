# Age Policy and Handling of Minors — MaskChat

**Version:** 1.0
**Last revised:** 2026-05-19
**Effective date:** 2026-05-19

This Policy sets the minimum age of access to the MaskChat Service, the measures preventing use by minors, and the Operator's procedure on detecting such use. It applies in line with: COPPA (15 U.S.C. §§ 6501–6506; 16 CFR Part 312), UN CRC General Comment No. 25, Online Safety Act 2023 (UK), DSA Art. 28, CAADCA (Cal. Civ. Code §1798.99.28), AVMSD (EU 2010/13), Art. 6.17 of the Russian Code of Administrative Offences, Belarus Law on Protection of Children from Information Harmful to Their Health and Development (2013), and other applicable provisions.

## 1. Minimum age

1.1. The Service is **strictly prohibited** for persons under **18 (eighteen) years**, regardless of the user's jurisdiction.

1.2. This age exceeds the minimums set by most applicable jurisdictions for basic online services (e.g. COPPA — 13; GDPR — 13–16 depending on the EU member state). The Operator intentionally sets a higher threshold given the nature of the Service (open communication, potential for emotional and romantic interactions) and to minimise legal and reputational risks.

## 2. Age-protection mechanisms

| Mechanism | Description | Active |
|---|---|---|
| Age check-box at first entry | The user explicitly confirms being 18+ via an unambiguously worded check-box; the consent is recorded in the `legal_accept` cookie and duplicated server-side | Day 1 (MVP) |
| 18+ text disclaimer on the home page | Visually prominent, not obscured by promo codes or dark patterns | Day 1 (MVP) |
| Auto-moderation stop signals | Detection of language implying a minor partner or grooming attempts (mentions of grade/school/under-18 age; photo requests; characteristic grooming phrases); a hit blocks the message and flags the conversation for manual review | Day 1 (MVP) |
| Manual moderation of suspected-minor signals | The Operator reviews each signal within 24 hours; on confirmation — account block, data erasure, referral to NCMEC/IWF (where grounded) and law enforcement | Day 1 (MVP) |
| Behavioural indicators | Monitoring of patterns atypical of adult users (mass age mentions, links to school events, etc.) with manual-review flags | Phase 2 |
| Privacy-preserving age estimation (Yoti or equivalent) | Optional biometric age estimation without selfie retention; the policy will be revisited on implementation | Phase 2 (see ADR-0003, ADR-0008) |
| Apple/Google App Store ratings (if a native client) | The store labels the app as 18+; not applicable at publication date | Phase 2 (Android/iOS) |

## 3. Action on suspecting a minor user

3.1. **Auto-moderation hit**:

- the message is blocked and not delivered to the partner;
- the sender receives a warning;
- the conversation is queued to manual moderation with "High" priority.

3.2. **Manual confirmation**:

- the account is blocked without an appeal right on the basis of "age below the permitted threshold";
- all related data is queued for deletion within 24 hours, except materials mandatorily retained under REPORT Act / DSA / FZ-149;
- the material is referred to NCMEC CyberTipline (US-jurisdiction), IWF (UK), ICMEC (cross-border indicators);
- where there is evidence of a criminal offence — referral to law enforcement of the applicable jurisdiction.

3.3. Notification of parents / guardians of a detected minor user is performed only where directly required by applicable law or a court order; otherwise the Operator cannot identify the parent without disclosing sensitive information and does not do so on its own initiative.

## 4. Grooming protection

4.1. The Service includes automated detection of grooming patterns:

- requests for intimate photos — detected and blocked;
- mentions of / pushing to meet before a meaningful acquaintance threshold — flagged for manual review;
- repeated attempts to extract the partner's age or push for identity documents — flagged for manual review;
- attempts to move the conversation into another messenger with the rationale "moderation is too tight here" — flagged.

4.2. Grooming incidents are prioritised for manual review within 1 hour of detection. On confirmation — instant ban + referral to law enforcement.

4.3. The internal detection and response standard contains sensitive information and is not disclosed publicly to avoid creating a "bypass map". On regulator request, it is provided in the appropriate format with the Operator's consent.

## 5. CSAM zero tolerance

5.1. Distribution, solicitation, exchange or any related actions in respect of child sexual exploitation material are **prohibited without exception**.

5.2. On detection of CSAM:

- the Operator immediately blocks the content;
- preserves the content and metadata in encrypted storage for subsequent referral to NCMEC and/or law enforcement;
- prepares a NCMEC CyberTipline report as soon as reasonably possible;
- deletes the account and prevents recreation by technical means using the same identifiers;
- records the incident in the security register.

5.3. The retention period for CSAM material referred to NCMEC is **365 days** in line with REPORT Act 2024.

## 6. Transparency on child safety

6.1. As part of the annual transparency report the Operator discloses anonymised data:

- count of confirmed suspected-minor cases;
- count of referrals to NCMEC / IWF;
- count of auto-moderation grooming warnings;
- average response time on the high-priority queue.

6.2. Specific detection indicators and thresholds are not disclosed.

## 7. What users should do

7.1. If a partner shows signs of being a minor or behaves suspiciously — **immediately**:

- end the conversation;
- press "Report" with the "Possible minor / grooming" category;
- **do not save** screenshots and do not forward material to third parties — this may itself amount to distribution.

7.2. If material resembling CSAM appears in a conversation — act as in §7.1 and **do not forward** it to anyone other than via the in-app report.

## 8. Relationship with the Privacy Policy

In line with the Privacy Policy, the Operator stores only the minimum necessary data. For incidents involving a possible minor the following exceptions to the general minimisation rule apply:

- extended retention of NCMEC-referred materials, up to 365 days;
- retention of technical identifiers to prevent re-registration.

These exceptions are expressly contemplated by REPORT Act 2024, Art. 10.1 of FZ-149, and Belarus Law No. 108-Z.

## 9. UK Online Safety Act 2023 — separate posture

9.1. Application to the Service:

- under s. 3 OSA the Service qualifies as a user-to-user service;
- under s. 9 OSA the Operator maintains an Illegal Content Risk Assessment (internal document `legal/sop/uk-osa-risk-assessment.md`);
- under s. 11 OSA the Operator maintains a Children's Access Assessment (internal document `legal/sop/uk-osa-childrens-access-assessment.md`).

9.2. Highly effective age assurance under s. 12 OSA.

Self-declaration via a checkbox is **not considered** highly effective under Ofcom Guidance (January 2025). Until one of the methods recognised by Ofcom as highly effective (third-party photo-ID, facial age estimation, credit-card hash, open banking, cryptographic age assurance) is implemented, the Service is **not available** to users in the United Kingdom. Access is restricted at the CDN layer (Cloudflare WAF) with an explanation page at `/blocked/uk`.

The corresponding decision is recorded in `docs/adr/0016-age-assurance.md`.

9.3. Review trigger.

UK access will be restored:

- upon implementation of highly effective age assurance, or
- upon a change in Ofcom Guidance accepting self-declaration for services without pornography (unlikely), or
- by a separate ADR.

## 10. Contacts

| Purpose | Address |
|---|---|
| Reports of possible age-policy violations | abuse@maskchat.app |
| Regulator requests regarding child safety | legal@maskchat.app |
| Ofcom liaison | legal@maskchat.app (subject prefix `[Ofcom]`) |

## ChangeLog

- **2026-05-19 v1.0** — first publication of the Age & Safety Policy; strict 18+; CSAM zero tolerance; detection mechanisms; UK OSA posture — geoblock until third-party age assurance.
