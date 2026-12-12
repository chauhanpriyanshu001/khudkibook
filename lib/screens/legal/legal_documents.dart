import 'package:flutter/material.dart';

enum LegalDocId {
  terms,
  privacy,
  disclaimer,
  dmca,
  editorial,
  about,
  contact,
}

@immutable
class LegalLink {
  const LegalLink(this.label, this.url);

  final String label;
  final String url;
}

@immutable
class LegalSection {
  const LegalSection({
    required this.title,
    required this.paragraphs,
    this.bullets = const <String>[],
    this.ordered = false,
  });

  final String title;
  final List<String> paragraphs;
  final List<String> bullets;
  final bool ordered;
}

@immutable
class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.updated,
    required this.path,
    required this.sections,
    this.links = const <LegalLink>[],
  });

  final LegalDocId id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String updated;
  final String path;
  final List<LegalSection> sections;
  final List<LegalLink> links;

  String get url => 'https://khudkibook.in$path';
}

const String _supportEmail = 'mailto:support@khudkibook.in';
const String _contactPage = 'https://khudkibook.in/contact';

const List<LegalDocument> legalDocuments = <LegalDocument>[
  LegalDocument(
    id: LegalDocId.terms,
    title: 'Terms & Conditions',
    subtitle: 'The rules for using Khudkibook and its services.',
    icon: Icons.gavel_rounded,
    updated: 'Effective 19 September 2026',
    path: '/termsofservice',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/termsofservice'),
      LegalLink('Email support', _supportEmail),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: '1. Acceptance of Terms',
        paragraphs: <String>[
          'By using the Khudkibook mobile app, the website at https://khudkibook.in, or any related service, you agree to be bound by these Terms and Conditions and you accept responsibility for complying with applicable local laws. If you do not agree with any part of these terms, please do not use Khudkibook.',
          'The materials made available through Khudkibook are protected by applicable copyright and trademark law.',
        ],
      ),
      LegalSection(
        title: '2. Purpose of Khudkibook',
        paragraphs: <String>[
          'Khudkibook is a free educational resource that provides Gujarat Technological University (GTU) study material — including textbooks, official syllabi and previous year question papers — to engineering students. The service is provided free of charge for personal, non-commercial, educational use.',
          'Khudkibook is an independent student resource. It is not affiliated with, endorsed by, or operated by Gujarat Technological University or any other university or board.',
        ],
      ),
      LegalSection(
        title: '3. Accounts and Registration',
        paragraphs: <String>[
          'Downloading study material does not require an account. An account is needed only for optional features such as syncing, community chat and contributing material. If you register, you agree to provide accurate information, keep your credentials secure, and be responsible for activity under your account.',
          'You must be at least 13 years old to create an account. We may suspend or remove accounts that are used to spam, harass others, infringe copyright, or otherwise break these Terms.',
        ],
      ),
      LegalSection(
        title: '4. Acceptable Use',
        paragraphs: <String>[
          'You agree not to:',
        ],
        bullets: <String>[
          'Use the materials for any commercial purpose or public display without prior written consent.',
          'Modify, copy, republish or redistribute downloaded materials without prior written consent.',
          'Reverse engineer, decompile or scrape the app, the website, or the systems behind them.',
          'Remove copyright or other proprietary notices from any material.',
          'Transfer materials to another person or mirror them on another server or website.',
          'Post unlawful, abusive, hateful or misleading content in chat, comments or contributions.',
        ],
      ),
      LegalSection(
        title: '5. Intellectual Property & Copyright',
        paragraphs: <String>[
          'All original content, branding, logos, design and study material created by Khudkibook are owned by Khudkibook and protected by intellectual property laws.',
          'Some books, papers and syllabus documents are sourced from public educational portals (including the official GTU website) or shared by contributors for educational purposes. All trademarks and copyrights remain with their respective owners.',
          'If you are a copyright owner or authorised agent and believe any material on Khudkibook infringes your copyright, contact us and we will review and, where appropriate, remove or disable access to it promptly. See our DMCA Policy for details.',
        ],
      ),
      LegalSection(
        title: '6. Your Contributions',
        paragraphs: <String>[
          'When you upload notes, papers or other material, you confirm that it is your own work or that you have the right to share it, and you grant Khudkibook a non-exclusive, royalty-free licence to host and display it for students. You keep ownership of your work.',
          'Contributions are reviewed before they are published. We may reject, edit, relabel or remove any contribution that is inaccurate, duplicated, infringing, unsafe or off-topic, and we may remove content to comply with a valid rights holder request.',
        ],
      ),
      LegalSection(
        title: '7. Community and Chat',
        paragraphs: <String>[
          'Community features are provided for study discussion. Be respectful, stay on topic, and do not share personal information, pirated material, exam malpractice content or anything unlawful. Moderators may remove messages and restrict accounts to keep the community safe, and you can report a message from within the app.',
        ],
      ),
      LegalSection(
        title: '8. Disclaimer',
        paragraphs: <String>[
          'All material on Khudkibook is provided "as is". Khudkibook makes no warranties, express or implied, and does not represent that any material is accurate, complete or reliable. Syllabi, exam patterns and paper links may change — always verify current information against official GTU sources.',
        ],
      ),
      LegalSection(
        title: '9. Limitation of Liability',
        paragraphs: <String>[
          'Khudkibook and its suppliers are not liable for damages arising from the use of, or inability to use, the app or its materials, even if we have been advised of the possibility of such damage. Some jurisdictions do not allow certain limitations of liability, so these limits may not apply to you.',
        ],
      ),
      LegalSection(
        title: '10. External Links and Advertising',
        paragraphs: <String>[
          'Khudkibook links to external websites such as GTU portals and book repositories for your convenience. We have not reviewed every linked site and are not responsible for their content. A link does not imply endorsement, and you use linked sites at your own risk.',
          'The app and website may display advertisements served by third-party networks, including Google AdSense and Google Mobile Ads. We do not control the content of those advertisements and you interact with advertisers at your own discretion.',
        ],
      ),
      LegalSection(
        title: '11. Privacy',
        paragraphs: <String>[
          'Our Privacy Policy explains what information the app and website collect and how we use it. It forms part of these Terms. You can read it from the Legal & policies section of the app.',
        ],
      ),
      LegalSection(
        title: '12. Changes to These Terms',
        paragraphs: <String>[
          'We may revise these Terms at any time. The current version is always available in the app and on the website. By continuing to use Khudkibook after a change, you agree to the updated Terms.',
        ],
      ),
      LegalSection(
        title: '13. Governing Law and Contact',
        paragraphs: <String>[
          'Any claim relating to Khudkibook is governed by the laws of the Republic of India, without regard to its conflict of law provisions.',
          'For questions about these Terms, email support@khudkibook.in or use the Contact option in the app.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.privacy,
    title: 'Privacy Policy',
    subtitle: 'How Khudkibook collects, uses and protects your information.',
    icon: Icons.privacy_tip_outlined,
    updated: 'Effective 19 September 2026',
    path: '/privacypolicy',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/privacypolicy'),
      LegalLink('Email support', _supportEmail),
      LegalLink('Google Ads settings', 'https://adssettings.google.com/authenticated'),
      LegalLink('Google advertising privacy', 'https://policies.google.com/technologies/ads'),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'Introduction',
        paragraphs: <String>[
          'At Khudkibook, available at https://khudkibook.in and in the Khudkibook mobile app, protecting your privacy is a priority. This policy explains what information we collect, why we collect it, and the choices you have.',
          'This policy applies to the Khudkibook app and website. It does not cover information you provide offline or on third-party services that link to us. For questions, email support@khudkibook.in.',
        ],
      ),
      LegalSection(
        title: 'Consent',
        paragraphs: <String>[
          'By using the app or website, you consent to this Privacy Policy and agree to its terms. Where an account is created, you also confirm that you have read this policy and the Terms & Conditions.',
        ],
      ),
      LegalSection(
        title: 'Information We Collect',
        paragraphs: <String>[
          'We collect only what is needed to run the service. Depending on which features you use, that includes:',
        ],
        bullets: <String>[
          'Account information: email address, display name/username and authentication details, stored with Firebase Authentication.',
          'Profile information: course, branch, semester and preferences that you choose to set.',
          'Contributions: files, titles, descriptions and review status for material you upload.',
          'Community content: chat messages you send, reports you file, and basic moderation records.',
          'Feedback: the email address and message you provide when you contact us or send feedback.',
          'Device and notification data: a device token if you allow notifications, so GTU updates can reach you.',
          'Local data: downloaded files, reading progress and settings stored on your device.',
        ],
      ),
      LegalSection(
        title: 'How We Use Your Information',
        paragraphs: <String>[
          'We use the information to:',
        ],
        bullets: <String>[
          'Provide, operate and maintain the app and website.',
          'Personalise study material by branch and semester and remember your progress.',
          'Moderate chat and contributions, respond to reports, and prevent abuse or fraud.',
          'Reply to feedback, book requests and support messages.',
          'Send GTU circular and exam updates if you have allowed notifications.',
          'Understand usage with analytics so we can improve navigation and fix broken links.',
        ],
      ),
      LegalSection(
        title: 'Advertising and Analytics',
        paragraphs: <String>[
          'We use Google AdSense on the website and Google Mobile Ads in the app to display advertisements. Google may use cookies or advertising identifiers to serve ads based on your visits to this and other sites. You can opt out of personalised advertising through Google Ads Settings, and you can read Google & the Digital Advertising Alliance privacy information using the links above.',
          'We use Google Analytics and Microsoft Clarity on the website to understand how visitors use the site, including pages viewed, device type and approximate location. Clarity may record anonymised session replays and heatmaps. Third-party ad networks may also receive your IP address when their ads load. We do not control their cookies or their practices.',
        ],
      ),
      LegalSection(
        title: 'Log Files and Cookies',
        paragraphs: <String>[
          'Like most websites, Khudkibook uses log files that record IP addresses, browser type, internet service provider, timestamps, referring/exit pages and clicks. This information is not linked to personally identifiable information and is used to analyse trends and administer the site.',
          'The website uses cookies to remember preferences and improve your experience. You can disable cookies in your browser settings; some parts of the website may then work differently. The mobile app does not use browser cookies.',
        ],
      ),
      LegalSection(
        title: 'Sharing and Service Providers',
        paragraphs: <String>[
          'We do not sell your personal information. We share it only with service providers that help us operate Khudkibook — Google/Firebase for authentication, database, storage, notifications, analytics and ads — and only as needed for those purposes. We may also disclose information if required by law or to protect the safety and rights of users.',
        ],
      ),
      LegalSection(
        title: 'Data Retention and Security',
        paragraphs: <String>[
          'We keep account, feedback and contribution data for as long as your account is active or as needed to provide the service and comply with legal obligations. Downloaded files and preferences stay on your device until you remove them or clear the app data.',
          'We use reasonable administrative and technical safeguards to protect your information, but no method of transmission or storage is completely secure. Keep your password private and contact us if you suspect unauthorised access.',
        ],
      ),
      LegalSection(
        title: 'Your Privacy Rights',
        paragraphs: <String>[
          'Depending on where you live, you may have the right to access, correct, export or delete your personal data, to restrict or object to processing, or to withdraw consent. California consumers may request disclosure, deletion, or that their data not be sold; we do not sell personal data.',
        ],
        bullets: <String>[
          'The right to access — request a copy of your personal data.',
          'The right to rectification — correct information you believe is inaccurate.',
          'The right to erasure — request deletion under certain conditions.',
          'The right to restrict or object to processing under certain conditions.',
          'The right to data portability — receive your data in a portable format.',
        ],
      ),
      LegalSection(
        title: 'Children\'s Information',
        paragraphs: <String>[
          'Khudkibook does not knowingly collect personally identifiable information from children under 13. If you believe a child has provided such information, contact us immediately and we will remove it from our records. Parents and guardians are encouraged to supervise children\'s online activity.',
        ],
      ),
      LegalSection(
        title: 'Changes to This Policy',
        paragraphs: <String>[
          'We may update this policy from time to time. Changes take effect as soon as they are posted in the app and on the website, so please review this page periodically.',
        ],
      ),
      LegalSection(
        title: 'Contact Us',
        paragraphs: <String>[
          'For questions or requests about privacy, email support@khudkibook.in or use the Contact option in the app. We aim to respond within one month to data rights requests.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.disclaimer,
    title: 'Disclaimer',
    subtitle: 'Important information about the content on Khudkibook.',
    icon: Icons.info_outline_rounded,
    updated: 'Updated 19 September 2026',
    path: '/disclaimer',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/disclaimer'),
      LegalLink('Email support', _supportEmail),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'General Disclaimer',
        paragraphs: <String>[
          'Khudkibook is an educational platform created for GTU engineering students to help them access syllabi, textbooks and previous year question papers in one place. We aim to make learning resources more accessible to students.',
        ],
      ),
      LegalSection(
        title: 'Copyright & Intellectual Property',
        paragraphs: <String>[
          'Textbooks, study materials, question papers and other content referenced in the app belong to their respective authors, publishers and/or GTU. We do not claim ownership of copyrighted material. Links to publicly available resources are provided for educational purposes only.',
          'If you believe any content on Khudkibook violates your copyright, contact us through the DMCA Policy or email support@khudkibook.in and we will take appropriate action promptly.',
        ],
      ),
      LegalSection(
        title: 'Accuracy of Information',
        paragraphs: <String>[
          'While we strive to keep information accurate and up to date, we make no warranties about the completeness, reliability or accuracy of the content. Syllabi, exam dates and paper availability may change according to GTU notifications. Always verify with official GTU sources.',
        ],
      ),
      LegalSection(
        title: 'External Links',
        paragraphs: <String>[
          'The app and website may link to external sites, including Google Drive, GitHub and the GTU website. We have no control over the nature, content or availability of those sites, and inclusion of a link does not imply endorsement.',
        ],
      ),
      LegalSection(
        title: 'Educational Purpose Only',
        paragraphs: <String>[
          'Khudkibook is intended for educational and informational purposes only. It is not affiliated with, endorsed by, or connected to Gujarat Technological University or any other university or board.',
        ],
      ),
      LegalSection(
        title: 'Limitation of Liability',
        paragraphs: <String>[
          'Under no circumstances shall Khudkibook be liable for any loss or damage arising from use of the app or website, or from reliance on any content provided therein.',
        ],
      ),
      LegalSection(
        title: 'Contact',
        paragraphs: <String>[
          'For questions about this disclaimer, email support@khudkibook.in.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.dmca,
    title: 'DMCA Policy',
    subtitle: 'How to report copyrighted material on Khudkibook.',
    icon: Icons.copyright_outlined,
    updated: 'Updated 19 September 2026',
    path: '/dmca',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/dmca'),
      LegalLink('Email a takedown request', _supportEmail),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'Our Commitment',
        paragraphs: <String>[
          'Khudkibook respects the intellectual property rights of others and expects its users to do the same. In accordance with the Digital Millennium Copyright Act of 1998, we respond expeditiously to valid claims of copyright infringement.',
        ],
      ),
      LegalSection(
        title: 'Reporting Copyright Infringement',
        paragraphs: <String>[
          'If you believe your copyrighted work is accessible through Khudkibook in a way that infringes your rights, notify us with the following information:',
        ],
        bullets: <String>[
          'A physical or electronic signature of the copyright owner or a person authorised to act on their behalf.',
          'Identification of the copyrighted work claimed to have been infringed.',
          'Identification and location of the material, including its URL, with enough detail for us to find it.',
          'Your contact information: name, address, telephone number and email address.',
          'A statement that you have a good faith belief the use is not authorised by the copyright owner, its agent, or the law.',
          'A statement that the information is accurate and, under penalty of perjury, that you are authorised to act on behalf of the owner.',
        ],
      ),
      LegalSection(
        title: 'Send Your Notice To',
        paragraphs: <String>[
          'Email: support@khudkibook.in',
          'Subject: DMCA Takedown Request',
        ],
      ),
      LegalSection(
        title: 'Counter-Notice',
        paragraphs: <String>[
          'If you believe your content was removed or disabled by mistake or misidentification, you may send a counter-notice with the information required by the DMCA and we will review it.',
        ],
      ),
      LegalSection(
        title: 'Response Time',
        paragraphs: <String>[
          'We respond to valid DMCA notices within 48 hours and take appropriate action, including removing or disabling access to the material in question.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.editorial,
    title: 'Editorial Policy',
    subtitle: 'How we source, verify and update what we publish.',
    icon: Icons.policy_outlined,
    updated: 'Last updated 15 October 2026',
    path: '/editorial-policy',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/editorial-policy'),
      LegalLink('Send a correction', _supportEmail),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'What We Publish',
        paragraphs: <String>[
          'Khudkibook helps GTU Diploma and Degree engineering students find the right material fast. Everything we publish falls into one of four clearly labelled groups:',
        ],
        bullets: <String>[
          'Official documents: GTU syllabus PDFs, circulars and previous year papers linked from their official sources so students read the authoritative version.',
          'Original guides: articles written by our team explaining exam rules, preparation strategies and academic procedures.',
          'Structured subject pages: subject code, credits, semester, unit-wise syllabus and available material organised in one place.',
          'AI-assisted study notes: a small number of self-study chapters drafted with a locally-run language model and clearly labelled as AI-generated study material that must be cross-checked with the official syllabus.',
        ],
      ),
      LegalSection(
        title: 'How We Source & Verify',
        paragraphs: <String>[
          'Our process is:',
        ],
        bullets: <String>[
          'Official first: subject codes, credits, unit names and exam dates come from GTU syllabus and circular documents, not third-party summaries.',
          'Automated checking: a monitoring job compares official notices with what we show and republishes a post when a circular changes.',
          'Human review: original guides and AI-assisted chapters are read before publishing, and unreviewed drafts are not indexed.',
          'Link hygiene: material that is no longer available is removed rather than left as a dead link.',
        ],
      ),
      LegalSection(
        title: 'Our Use of AI',
        paragraphs: <String>[
          'We use language models as a drafting tool, not as an author. AI-assisted notes are generated from the official unit-wise syllabus for the subject code, then reviewed and visibly labelled. They supplement the official textbook and syllabus — never replace them.',
          'Every AI-assisted page carries a visible verification reminder, AI-assisted chapters do not carry advertising until individually reviewed, and original news and guide articles are written by our team.',
        ],
      ),
      LegalSection(
        title: 'Accuracy, Corrections & Copyright',
        paragraphs: <String>[
          'University rules, codes and dates change. If you spot an error, email us and we will correct it and note the change. Verified corrections are normally made within a few working days.',
          'We link to official documents and do not claim ownership of university material. Rights holders can request removal through our DMCA Policy.',
        ],
      ),
      LegalSection(
        title: 'Tell Us What\'s Wrong',
        paragraphs: <String>[
          'Spotted a broken link, a wrong subject code or a missing subject? Use Send feedback in the app or email support@khudkibook.in. We act on student reports first.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.about,
    title: 'About Khudkibook',
    subtitle: 'Who we are and why this app exists.',
    icon: Icons.school_outlined,
    updated: 'About',
    path: '/about',
    links: <LegalLink>[
      LegalLink('Read on the website', 'https://khudkibook.in/about'),
      LegalLink('Instagram', 'https://www.instagram.com/khudkibook/'),
      LegalLink('Email support', _supportEmail),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'Study Free. Study Smart.',
        paragraphs: <String>[
          'Khudkibook is an independent, student-run platform for engineering students studying under Gujarat Technological University (GTU), covering both Diploma and BE Degree programmes. Every syllabus, previous year paper and textbook link we provide is free to access.',
        ],
      ),
      LegalSection(
        title: 'Our Mission',
        paragraphs: <String>[
          'Good study material is often expensive or scattered across dozens of websites. Khudkibook brings textbooks, official syllabi and solved previous year papers for every branch and semester onto one fast, mobile-friendly platform.',
          'We focus on connecting every subject to the right official syllabus and recent papers, and keeping everything organised by branch and semester so it can be found in seconds.',
        ],
      ),
      LegalSection(
        title: 'Why Students Use Us',
        paragraphs: <String>[
          'Our commitments:',
        ],
        bullets: <String>[
          '100% free downloads — no payments, no OTP tricks and no premium lockouts.',
          'Complete branch coverage across Diploma and BE programmes.',
          'English and Gujarati resources where available.',
          'Official syllabus links so you study the right topics.',
          'Previous year papers updated every exam session.',
          'An offline-friendly Android app for reading on the go.',
        ],
      ),
      LegalSection(
        title: 'Who Runs Khudkibook',
        paragraphs: <String>[
          'Khudkibook is built and maintained by Chauhan Priyanshu, a GTU engineering graduate. It started as a folder of question papers shared with classmates and grew into a platform used by students across Gujarat.',
          'We prioritise accurate GTU references and only list resources we can verify. Our editorial policy explains how we research and update content.',
        ],
      ),
    ],
  ),
  LegalDocument(
    id: LegalDocId.contact,
    title: 'Contact Us',
    subtitle: 'Reach the team for requests, fixes and questions.',
    icon: Icons.contact_support_outlined,
    updated: 'Support',
    path: '/contact',
    links: <LegalLink>[
      LegalLink('Contact on the website', _contactPage),
      LegalLink('Email support', _supportEmail),
      LegalLink('Instagram', 'https://www.instagram.com/khudkibook/'),
    ],
    sections: <LegalSection>[
      LegalSection(
        title: 'Get In Touch',
        paragraphs: <String>[
          'Found a broken download link, missing a book, or have an idea to make Khudkibook better? Every message goes straight to the team. We usually reply within 24–48 hours.',
        ],
        bullets: <String>[
          'Email: support@khudkibook.in — for book requests, corrections and partnership enquiries.',
          'Instagram: @khudkibook — for new uploads, exam updates and study tips.',
          'In the app: use Send feedback from the You tab to report an issue without leaving Khudkibook.',
        ],
      ),
      LegalSection(
        title: 'How We Can Help',
        paragraphs: <String>[
          'Include the subject name, subject code (for example 3300001), branch and semester where relevant so we can act quickly.',
        ],
        bullets: <String>[
          'Book requests: tell us which textbook is missing and we will try to add it.',
          'Paper updates: report a missing exam session and we will check our archive.',
          'Syllabus corrections: send the subject code and the year of your scheme.',
          'App help: mention your device and Khudkibook app version.',
        ],
      ),
      LegalSection(
        title: 'Your Details Stay Yours',
        paragraphs: <String>[
          'Information you send us is used only to respond to your message and is never shared with anyone else. See our Privacy Policy for details.',
        ],
      ),
    ],
  ),
];

LegalDocument legalDocumentFor(LegalDocId id) {
  return legalDocuments.firstWhere((LegalDocument document) => document.id == id);
}
