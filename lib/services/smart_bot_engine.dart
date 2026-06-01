// lib/services/smart_bot_engine.dart

/// ─────────────────────────────────────────────────────────────────────────────
/// SMART BOT ENGINE — Intent-based NLP-like classifier for AccelLearn Support
/// ─────────────────────────────────────────────────────────────────────────────

class BotIntent {
  final String id;
  final List<String> phrases;   // multi-word triggers (high weight)
  final List<String> keywords;  // single-word triggers (lower weight)
  final String response;
  final List<String> followUps;

  const BotIntent({
    required this.id,
    required this.phrases,
    required this.keywords,
    required this.response,
    this.followUps = const [],
  });

  double score(String input) {
    final lower = input.toLowerCase();
    double s = 0;

    for (final p in phrases) {
      if (lower.contains(p.toLowerCase())) s += 3.0;
    }
    for (final k in keywords) {
      if (lower.contains(k.toLowerCase())) s += 1.0;
    }
    return s;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// KNOWLEDGE BASE
// ─────────────────────────────────────────────────────────────────────────────

const List<BotIntent> kBotIntents = [

  // ── GREETINGS ──
  BotIntent(
    id: 'greeting',
    phrases: ['good morning', 'good afternoon', 'good evening', 'good day'],
    keywords: ['hello', 'hi', 'hey', 'hii', 'hiii', 'sup', 'yo', 'howdy', 'greetings'],
    response: "Hello! 👋 I'm the AccelLearn AI assistant. I can help with:\n\n"
        "• Premium subscription & payments\n"
        "• Quiz Mode & scoring\n"
        "• Past questions & uploads\n"
        "• Account & profile settings\n"
        "• Technical issues\n\n"
        "What do you need help with?",
    followUps: ['How do I get Premium?', 'How does Quiz Mode work?', 'I have a payment issue'],
  ),

  // ── PREMIUM / SUBSCRIPTION ──
  BotIntent(
    id: 'premium',
    phrases: ['get premium', 'buy premium', 'become premium', 'go premium', 'premium plan',
      'premium subscription', 'subscribe to premium', 'how to subscribe', 'want premium',
      'upgrade to premium', 'premium access', 'unlock premium'],
    keywords: ['premium', 'subscribe', 'subscription', 'upgrade'],
    response: "💎 **AccelLearn Premium** gives you full access to:\n\n"
        "✅ Model answers for all theory questions\n"
        "✅ MCQ correct answers highlighted\n"
        "✅ Detailed explanations & marking guides\n"
        "✅ Answer PDF downloads\n"
        "✅ Quiz Mode with scoring\n"
        "✅ No ads!\n\n"
        "**How to subscribe:**\n"
        "1. Go to your **Profile** → tap **Premium**\n"
        "2. Tap **Subscribe**\n"
        "3. Pay via Paystack (Card, Transfer, OPay, etc.)\n\n"
        "💰 Price is dynamically set by the admin (check the Premium screen for current pricing).\n"
        "📅 Subscription renews every 30 days.",
    followUps: ['How much is Premium?', 'I paid but not activated', 'How do I cancel?'],
  ),

  // ── PREMIUM PRICING ──
  BotIntent(
    id: 'premium_price',
    phrases: ['how much', 'what is the price', 'cost of premium', 'premium price',
      'subscription price', 'how much is it', 'what does it cost', 'pricing'],
    keywords: ['price', 'cost', 'amount', 'naira', 'expensive', 'cheap', 'afford'],
    response: "💰 **Premium Pricing**\n\n"
        "The subscription price is set dynamically by the AccelLearn team and may change over time. "
        "To see the current price:\n\n"
        "1. Go to **Profile** → **Premium**\n"
        "2. The current price is displayed on the golden badge\n\n"
        "Payment is processed securely via **Paystack** and renews every 30 days.",
    followUps: ['How do I subscribe?', 'What payment methods?'],
  ),

  // ── PAYMENT ISSUES ──
  BotIntent(
    id: 'payment_issue',
    phrases: ['payment failed', 'payment not working', 'paid but not activated',
      'paid but still free', 'money deducted', 'debited but', 'charged but',
      'payment issue', 'payment problem', 'premium not showing', 'still not premium',
      'i paid but', 'already paid', 'took my money'],
    keywords: ['debit', 'deducted', 'charged', 'transaction'],
    response: "💳 **Payment Issues**\n\n"
        "If you paid but Premium isn't active:\n\n"
        "1. Go back to **Profile → Premium**\n"
        "2. Tap **\"Already paid? Tap to verify\"** button\n"
        "3. Wait a few seconds for verification\n\n"
        "⏱️ Sometimes Paystack takes 1-2 minutes to confirm. If it still doesn't work after 5 minutes:\n\n"
        "• Make sure you have internet connection\n"
        "• Try logging out and back in\n"
        "• The system auto-checks your payment status on every app launch\n\n"
        "If nothing works, I can escalate this to our team with your payment details.",
    followUps: ['Escalate to support team', 'What payment methods are available?'],
  ),

  // ── PAYMENT METHODS ──
  BotIntent(
    id: 'payment_methods',
    phrases: ['payment method', 'how to pay', 'pay with', 'opay payment', 'card payment',
      'bank transfer', 'payment options', 'which payment'],
    keywords: ['opay', 'paystack', 'card', 'transfer', 'ussd', 'bank'],
    response: "💳 **Payment Methods** (via Paystack)\n\n"
        "AccelLearn supports:\n"
        "• 💳 **Debit/Credit Card** — Visa, Mastercard, Verve\n"
        "• 🏦 **Bank Transfer** — Pay to a generated account number\n"
        "• 📱 **OPay** — Opens the OPay app directly\n"
        "• 📱 **Other mobile wallets** — Kuda, PalmPay, etc.\n"
        "• 📲 **USSD** — For users without internet banking\n\n"
        "All payments are secured by Paystack. Your card details are never stored in our app.",
    followUps: ['OPay is not working', 'I prefer bank transfer'],
  ),

  // ── OPAY ISSUES ──
  BotIntent(
    id: 'opay_issue',
    phrases: ['opay not working', 'opay failed', 'opay error', 'opay app',
      'cant open opay', "can't open opay", 'opay not opening'],
    keywords: ['opay'],
    response: "📱 **OPay Payment Issues**\n\n"
        "If OPay isn't opening:\n\n"
        "1. Make sure the **OPay app is installed** on your phone\n"
        "2. Make sure OPay is **updated** to the latest version\n"
        "3. Try again — it should open the OPay app automatically\n\n"
        "If it still fails, try **Card** or **Bank Transfer** instead — they work without any external app.\n\n"
        "💡 This is a known issue on some older Android devices. We're actively working with Paystack to improve compatibility.",
  ),

  // ── REFUND ──
  BotIntent(
    id: 'refund',
    phrases: ['want refund', 'get refund', 'money back', 'refund my money',
      'refund policy', 'can i get refund', 'request refund'],
    keywords: ['refund', 'reimburse', 'chargeback'],
    response: "💸 **Refund Policy**\n\n"
        "If you were charged but didn't receive Premium access, please first try:\n"
        "1. **Profile → Premium → \"Already paid? Tap to verify\"**\n"
        "2. Restart the app\n\n"
        "If the issue persists, I can escalate this to our support team. They'll review the transaction and process a refund if applicable within 3-5 business days.\n\n"
        "Would you like me to escalate this?",
    followUps: ['Yes, escalate to support', 'Let me try verifying first'],
  ),

  // ── QUIZ MODE ──
  BotIntent(
    id: 'quiz',
    phrases: ['quiz mode', 'start quiz', 'take quiz', 'do quiz', 'how to quiz',
      'quiz feature', 'begin quiz', 'practice quiz', 'attempt quiz'],
    keywords: ['quiz', 'quizzes', 'test', 'exam', 'practice', 'mcq'],
    response: "🎯 **Quiz Mode** (Premium feature)\n\n"
        "Test yourself with past questions in timed quiz format!\n\n"
        "**How to start:**\n"
        "1. Tap the **\"Start a Quiz\"** card on your Dashboard\n"
        "2. Select **Session** and **Semester**\n"
        "3. Choose one or more **papers/courses**\n"
        "4. Configure settings (time limit, number of questions)\n"
        "5. Tap **Start Quiz**\n\n"
        "**Scoring:**\n"
        "• Each correct answer = points\n"
        "• Scoring ≥70% = +20 bonus points\n"
        "• Perfect score = +50 bonus!\n"
        "• Results are saved and shown on the Quiz Results screen\n\n"
        "⚡ Quiz Mode requires an active Premium subscription.",
    followUps: ['How are points calculated?', 'How do I get Premium?'],
  ),

  // ── STREAKS & POINTS ──
  BotIntent(
    id: 'streaks',
    phrases: ['how are points', 'earn points', 'get points', 'points system',
      'streak system', 'daily streak', 'login streak', 'how streaks work',
      'my streak', 'my points', 'my score'],
    keywords: ['streak', 'streaks', 'points', 'score', 'stats', 'leaderboard',
      'gamification', 'xp', 'rank', 'level'],
    response: "🔥 **Streaks & Points System**\n\n"
        "Earn points by using AccelLearn daily!\n\n"
        "📊 **How to earn:**\n"
        "• +5 pts — Daily login (once per day)\n"
        "• +10 pts — Completing a quiz\n"
        "• +20 bonus — Scoring ≥70% on a quiz\n"
        "• +50 bonus — Perfect quiz score!\n\n"
        "🔥 **Streaks:**\n"
        "• Log in every day to build your streak\n"
        "• Missing a day resets your streak to 0\n"
        "• Your streak count appears on the Dashboard\n\n"
        "📈 Check your stats on the **Home Dashboard** or **Profile** screen.",
    followUps: ['How does Quiz Mode work?', 'Where do I see my stats?'],
  ),

  // ── PAST QUESTIONS / Q&A ──
  BotIntent(
    id: 'past_questions',
    phrases: ['past question', 'past questions', 'find questions', 'where are questions',
      'question bank', 'previous exam', 'old exam', 'exam questions',
      'browse questions', 'search questions'],
    keywords: ['question', 'questions', 'paper', 'papers', 'qna', 'q&a'],
    response: "📄 **Past Questions (Q&A)**\n\n"
        "Browse and study past exam questions from your university!\n\n"
        "**How to access:**\n"
        "1. Tap the **Q&A** tab at the bottom of your screen\n"
        "2. Filter by **session**, **semester**, and **course**\n"
        "3. Tap any paper to view the questions\n\n"
        "**Features:**\n"
        "• View question PDFs directly in-app\n"
        "• 💎 Premium users can see model answers & explanations\n"
        "• Take quizzes from structured (MCQ) questions\n\n"
        "📤 Staff members can upload new past questions via the Q&A tab.",
    followUps: ['How do I upload questions?', 'Where are model answers?'],
  ),

  // ── UPLOAD QUESTIONS ──
  BotIntent(
    id: 'upload',
    phrases: ['upload question', 'upload past question', 'submit question',
      'how to upload', 'add question', 'upload pdf', 'share question'],
    keywords: ['upload', 'submit', 'contribute'],
    response: "📤 **Uploading Past Questions** (Staff only)\n\n"
        "**Steps:**\n"
        "1. Go to the **Q&A** tab\n"
        "2. Tap the **Upload** button\n"
        "3. Fill in: course title, course code, year level, session, semester\n"
        "4. Attach your **PDF file**\n"
        "5. Submit for review\n\n"
        "⚠️ All uploads go through **admin approval** before students can see them.\n\n"
        "💡 Only staff accounts can upload. If you're a staff member and can't find the upload button, check that your role is set to \"Staff\" in your profile.",
  ),

  // ── MODEL ANSWERS ──
  BotIntent(
    id: 'answers',
    phrases: ['model answer', 'model answers', 'correct answer', 'see answers',
      'view answers', 'answer pdf', 'where are answers', 'solutions',
      'marking guide', 'explanation'],
    keywords: ['answer', 'answers', 'solution', 'explanation', 'marking'],
    response: "📝 **Model Answers** (Premium only)\n\n"
        "Premium users get access to:\n"
        "• ✅ Model answers for theory questions\n"
        "• ✅ Correct MCQ answers highlighted\n"
        "• ✅ Detailed explanations\n"
        "• ✅ Marking guides\n"
        "• ✅ Answer PDFs\n\n"
        "**Where to find them:**\n"
        "• Open any paper in Q&A → tap **\"View Answer PDF\"**\n"
        "• In structured questions, answers show after quiz completion\n\n"
        "🔒 Not seeing answers? Make sure your Premium subscription is active.",
    followUps: ['How do I get Premium?', 'My premium is active but no answers'],
  ),

  // ── COURSES / HANDOUTS ──
  BotIntent(
    id: 'courses',
    phrases: ['course material', 'course handout', 'find handout', 'lecture note',
      'study material', 'where are handouts', 'download handout', 'browse courses'],
    keywords: ['course', 'courses', 'handout', 'handouts', 'material', 'materials',
      'lecture', 'notes', 'textbook'],
    response: "📚 **Courses & Handouts**\n\n"
        "Browse study materials uploaded by staff at your university.\n\n"
        "**How to access:**\n"
        "1. Tap the **Courses** tab (bottom navigation)\n"
        "2. Browse available handouts by course\n"
        "3. Tap to view PDFs directly in the app\n"
        "4. Download for offline access\n\n"
        "📌 Content is filtered by your university and department.\n"
        "If you don't see any materials, your university may not have uploads yet.\n\n"
        "👩‍🏫 Staff members can upload new handouts via the Courses tab.",
  ),

  // ── PROJECTS ──
  BotIntent(
    id: 'projects',
    phrases: ['final year project', 'research project', 'project material',
      'project document', 'buy project', 'unlock project'],
    keywords: ['project', 'projects', 'research', 'thesis', 'dissertation'],
    response: "📁 **Projects**\n\n"
        "The Projects tab has final year and research project materials.\n\n"
        "**How it works:**\n"
        "• Browse projects by department and year\n"
        "• Preview project abstracts for free\n"
        "• Some full documents require a small payment to unlock\n"
        "• Payment is per-project (one-time, not subscription)\n\n"
        "💡 Staff members can upload and manage project materials.",
  ),

  // ── NOTIFICATIONS ──
  BotIntent(
    id: 'notifications',
    phrases: ['notification settings', 'push notification', 'bell icon',
      'unread notification', 'notification not working', 'dont get notifications',
      'stop notifications'],
    keywords: ['notification', 'notifications', 'bell', 'alert', 'alerts', 'notify'],
    response: "🔔 **Notifications**\n\n"
        "Stay updated with in-app notifications!\n\n"
        "**Types of notifications:**\n"
        "• 🔥 Daily login streak updates\n"
        "• 🎯 Quiz completion results\n"
        "• ⚠️ Premium expiry warnings\n"
        "• 💳 Payment receipts\n"
        "• 📢 Messages from the AccelLearn team\n\n"
        "**Where to find them:**\n"
        "Tap the 🔔 bell icon in the top-right of your Dashboard.\n"
        "The red badge shows your unread count.\n"
        "Tap any notification to read the full message.",
  ),

  // ── PROFILE / AVATAR ──
  BotIntent(
    id: 'profile',
    phrases: ['edit profile', 'update profile', 'change name', 'change email',
      'change avatar', 'profile picture', 'my profile', 'change photo',
      'edit my information'],
    keywords: ['profile', 'avatar', 'photo', 'picture', 'emoji'],
    response: "👤 **Profile & Avatar**\n\n"
        "**Edit your profile:**\n"
        "1. Tap your avatar/profile icon in the top-right\n"
        "2. Edit your name, university, department\n"
        "3. Tap Save\n\n"
        "**Change your avatar:**\n"
        "1. Go to **Profile** → tap your avatar or the 📷 icon\n"
        "2. Choose from **24 fun emoji avatars**\n"
        "3. Tap **Done**\n\n"
        "Your avatar appears on your dashboard, profile, and throughout the app.",
    followUps: ['How do I change my university?', 'How do I change my password?'],
  ),

  // ── DARK MODE / THEME ──
  BotIntent(
    id: 'dark_mode',
    phrases: ['dark mode', 'light mode', 'switch theme', 'change theme',
      'dark theme', 'night mode', 'enable dark'],
    keywords: ['dark', 'theme', 'appearance', 'bright', 'light'],
    response: "🌙 **Dark Mode**\n\n"
        "Toggle dark mode for a comfortable viewing experience:\n\n"
        "1. Go to **Settings** (from the drawer menu or Profile)\n"
        "2. Toggle **Dark Mode** on/off\n\n"
        "Your preference is saved automatically and applies instantly to the entire app.",
  ),

  // ── PASSWORD / LOGIN ──
  BotIntent(
    id: 'password',
    phrases: ['forgot password', 'reset password', 'change password', 'lost password',
      'cant login', "can't login", 'unable to login', 'login problem',
      'cant sign in', "can't sign in", 'password not working', 'wrong password'],
    keywords: ['password', 'forgot', 'reset', 'login', 'signin'],
    response: "🔑 **Account & Password**\n\n"
        "**Forgot your password?**\n"
        "1. On the login screen, tap **\"Forgot password?\"**\n"
        "2. Enter your registered email\n"
        "3. Check your inbox (and spam folder!) for the reset link\n"
        "4. The link expires in **1 hour**\n\n"
        "**Can't log in?**\n"
        "• Make sure you're using the correct email\n"
        "• Check if your email is verified (check inbox for verification link)\n"
        "• Try resetting your password\n"
        "• If you signed up with Google, use the **Google Sign-In** button\n\n"
        "Still stuck? I can escalate this to our support team.",
    followUps: ['Escalate to support team', 'I signed up with Google'],
  ),

  // ── SIGNUP / REGISTRATION ──
  BotIntent(
    id: 'signup',
    phrases: ['create account', 'sign up', 'register', 'new account',
      'how to register', 'join accellearn', 'email verification',
      'verify email', 'verification link'],
    keywords: ['signup', 'register', 'registration', 'verification', 'verify'],
    response: "📝 **Creating an Account**\n\n"
        "**Sign up with Email:**\n"
        "1. Tap **Sign Up** on the welcome screen\n"
        "2. Enter your name, email, and password\n"
        "3. Select your university\n"
        "4. Choose your role (Student or Staff)\n"
        "5. Check your email for a **verification link**\n"
        "6. Tap the link to verify and you're in!\n\n"
        "**Sign up with Google:**\n"
        "Just tap the Google button — it's instant, no verification needed.\n\n"
        "⚠️ Can't find the verification email? Check your **spam/junk** folder.",
  ),

  // ── BIOMETRICS / SECURITY ──
  BotIntent(
    id: 'biometrics',
    phrases: ['fingerprint login', 'biometric login', 'face id', 'auto login',
      'enable fingerprint', 'biometric setup', 'secure login'],
    keywords: ['biometric', 'biometrics', 'fingerprint', 'faceid', 'facelock'],
    response: "🔐 **Biometric Login**\n\n"
        "Secure your app with fingerprint or face unlock!\n\n"
        "**Setup:**\n"
        "1. Go to **Settings**\n"
        "2. Enable **Biometrics** (you'll need to authenticate once)\n"
        "3. Optionally enable **Auto Login** — requires biometrics first\n\n"
        "With Auto Login enabled, you'll authenticate with your fingerprint/face each time you open the app.\n\n"
        "💡 Turning off biometrics automatically turns off auto login too.",
  ),

  // ── UNIVERSITY / DEPARTMENT ──
  BotIntent(
    id: 'university',
    phrases: ['change university', 'wrong university', 'update university',
      'change department', 'wrong department', 'update department',
      'switch university', 'my university'],
    keywords: ['university', 'department', 'faculty', 'school', 'institution'],
    response: "🏫 **University & Department**\n\n"
        "Your university and department affect which content you see.\n\n"
        "**To update:**\n"
        "1. Go to **Profile**\n"
        "2. Tap the edit icon or **\"Edit Profile\"**\n"
        "3. Update your university and department\n"
        "4. Tap **Save**\n\n"
        "📌 After changing, you'll see past questions and handouts relevant to your new university/department.",
  ),

  // ── APP INFO ──
  BotIntent(
    id: 'app_info',
    phrases: ['what is accellearn', 'about accellearn', 'who made this',
      'about this app', 'what does this app do', 'app purpose',
      'how does the app work'],
    keywords: ['accellearn', 'about', 'purpose', 'mission'],
    response: "📱 **About AccelLearn**\n\n"
        "AccelLearn is a mobile learning platform designed for Nigerian university students.\n\n"
        "**What it offers:**\n"
        "• 📄 Past exam questions organized by university, department, session & semester\n"
        "• 📚 Course handouts and lecture materials\n"
        "• 📁 Final year project materials\n"
        "• 🎯 Quiz Mode for self-testing\n"
        "• 🔥 Gamification with streaks, points & leaderboards\n"
        "• 💎 Premium tier with model answers & explanations\n\n"
        "Built with ❤️ to help students study smarter and ace their exams!",
  ),

  // ── BUG REPORT ──
  BotIntent(
    id: 'bug',
    phrases: ['report bug', 'found bug', 'app crashed', 'app not working',
      'something broke', 'screen freeze', 'not loading', 'error message',
      'app is slow', 'blank screen', 'white screen'],
    keywords: ['bug', 'error', 'crash', 'broken', 'glitch', 'freeze', 'lag', 'slow'],
    response: "🐛 **Found a Bug?**\n\n"
        "I'm sorry you're experiencing issues! For the best resolution:\n\n"
        "1. Switch to the **Bug Report** tab (right here in Support)\n"
        "2. Describe what happened, what you were doing, and your device\n"
        "3. Submit — it goes directly to our development team\n\n"
        "**Quick troubleshooting:**\n"
        "• 🔄 Try restarting the app\n"
        "• 📶 Check your internet connection\n"
        "• 📱 Make sure you have the latest app version\n"
        "• 🗑️ Clear app cache (Settings → Apps → AccelLearn → Clear Cache)\n\n"
        "If the problem persists, I can escalate it to our team.",
    followUps: ['Go to Bug Report tab', 'Escalate to support team'],
  ),

  // ── FEEDBACK ──
  BotIntent(
    id: 'feedback',
    phrases: ['leave feedback', 'give feedback', 'rate app', 'rate accellearn',
      'leave review', 'share feedback', 'app rating'],
    keywords: ['feedback', 'review', 'rating', 'suggestion', 'opinion'],
    response: "💬 **We'd Love Your Feedback!**\n\n"
        "Switch to the **Feedback** tab to:\n"
        "• ⭐ Rate your experience (1-5 stars)\n"
        "• ✍️ Share what you love or what could improve\n\n"
        "Your feedback directly shapes future updates. Every submission is read by the team!",
  ),

  // ── FEATURE REQUEST ──
  BotIntent(
    id: 'feature',
    phrases: ['request feature', 'new feature', 'add feature', 'wish list',
      'would be nice', 'you should add', 'can you add', 'feature idea',
      'feature suggestion'],
    keywords: ['feature', 'request', 'idea', 'wish', 'improve', 'add'],
    response: "💡 **Feature Requests**\n\n"
        "Got an idea to make AccelLearn better?\n\n"
        "1. Switch to the **Feature Request** tab\n"
        "2. Describe your idea and why it would be useful\n"
        "3. Submit — our team reads every suggestion!\n\n"
        "If your idea gets implemented, we'll let you know! 🎉",
  ),

  // ── CONTACT / SUPPORT ──
  BotIntent(
    id: 'contact',
    phrases: ['contact support', 'reach support', 'talk to human', 'real person',
      'speak to someone', 'customer service', 'contact team', 'email support',
      'talk to team', 'human support', 'live agent'],
    keywords: ['contact', 'support', 'help', 'agent', 'human', 'person', 'team'],
    response: "📬 **Contact AccelLearn Team**\n\n"
        "You can reach us through:\n\n"
        "• 🤖 **This chat** — for quick answers (90% of questions!)\n"
        "• 🐛 **Bug Report tab** — for technical issues\n"
        "• 💬 **Feedback tab** — for general comments\n"
        "• 💡 **Feature Request tab** — for new ideas\n\n"
        "For urgent issues, I can **escalate your case** directly to our team via email. "
        "They'll reach out to you within 24-48 hours.\n\n"
        "Would you like me to escalate?",
    followUps: ['Yes, escalate to support', 'No thanks, I found my answer'],
  ),

  // ── ESCALATE ──
  BotIntent(
    id: 'escalate',
    phrases: ['escalate', 'talk to human', 'real person', 'human agent',
      'connect me', 'reach out', 'send complaint', 'file complaint',
      'escalate to support', 'yes escalate', 'yes, escalate'],
    keywords: ['escalate', 'complaint', 'human'],
    response: "__ESCALATE__",
  ),

  // ── OFFLINE / DOWNLOAD ──
  BotIntent(
    id: 'offline',
    phrases: ['use offline', 'no internet', 'without internet', 'download for offline',
      'save offline', 'offline mode', 'work offline'],
    keywords: ['offline', 'download', 'cache', 'save'],
    response: "📶 **Offline Access**\n\n"
        "AccelLearn caches your basic data locally so some features work offline:\n\n"
        "• ✅ Previously viewed PDF documents (cached)\n"
        "• ✅ Your profile data and settings\n"
        "• ✅ Dark mode preference\n\n"
        "• ❌ Browsing new content requires internet\n"
        "• ❌ Payments require internet\n"
        "• ❌ Quiz submissions require internet\n\n"
        "💡 When you're back online, the app syncs everything automatically.",
  ),

  // ── STAFF FEATURES ──
  BotIntent(
    id: 'staff',
    phrases: ['staff features', 'staff account', 'i am staff', 'staff role',
      'what can staff do', 'staff access', 'become staff'],
    keywords: ['staff', 'lecturer', 'teacher', 'instructor', 'admin'],
    response: "👩‍🏫 **Staff Features**\n\n"
        "Staff accounts have additional capabilities:\n\n"
        "• 📤 **Upload past questions** (goes through admin approval)\n"
        "• 📚 **Upload course handouts** for students\n"
        "• 📁 **Upload project materials**\n"
        "• 🎯 **Full quiz access** (Premium features included)\n"
        "• 📊 **View all content** without restrictions\n\n"
        "**How to get a staff account:**\n"
        "Select \"Staff\" as your role during signup. If you need to change from Student → Staff, contact support.",
    followUps: ['How do I upload questions?', 'Escalate to support team'],
  ),

  // ── THANKS ──
  BotIntent(
    id: 'thanks',
    phrases: ['thank you', 'thanks a lot', 'thank you so much', 'thanks so much',
      'very helpful', 'that helped', 'problem solved', 'issue resolved'],
    keywords: ['thanks', 'thank', 'appreciate', 'helpful', 'resolved', 'solved', 'great'],
    response: "You're welcome! 😊 Glad I could help!\n\n"
        "Is there anything else you need assistance with?\n\n"
        "If not, happy studying! 📚🔥",
    followUps: ['I have another question', 'That\'s all, bye!'],
  ),

  // ── BYE ──
  BotIntent(
    id: 'bye',
    phrases: ['bye bye', 'see you', 'see ya', 'gotta go', 'thats all',
      "that's all"],
    keywords: ['bye', 'goodbye', 'later', 'ciao', 'done'],
    response: "Goodbye! 👋 Come back anytime you need help.\n\nHappy studying and good luck with your exams! 📚🎯🔥",
  ),

  // ── FRUSTRATION / NEGATIVE ──
  BotIntent(
    id: 'frustrated',
    phrases: ['this is useless', 'not helpful', 'waste of time', 'terrible app',
      'worst app', 'hate this', 'so frustrating', 'fed up', 'this sucks',
      'rubbish', 'scam', 'im angry', "i'm angry"],
    keywords: ['useless', 'terrible', 'worst', 'hate', 'frustrating', 'angry',
      'annoyed', 'scam', 'rubbish', 'trash'],
    response: "I'm really sorry you're having a bad experience. 😔\n\n"
        "I understand your frustration, and I want to help make things right.\n\n"
        "Would you like me to **escalate your issue directly to our support team**? "
        "A real person will review your case and get back to you within 24 hours.\n\n"
        "Just say **\"escalate\"** and I'll start the process.",
    followUps: ['Escalate to support team', 'Let me try again'],
  ),

  // ── ADS ──
  BotIntent(
    id: 'ads',
    phrases: ['remove ads', 'too many ads', 'disable ads', 'stop ads', 'ads annoying',
      'get rid of ads', 'no more ads'],
    keywords: ['ads', 'ad', 'advertising', 'advertisement', 'banner'],
    response: "📢 **About Ads**\n\n"
        "Free users see a small ad banner at the bottom of the screen. This helps us keep AccelLearn free!\n\n"
        "**Want to remove ads?** 💎 Upgrade to **Premium** — Premium users see **zero ads** plus get all the extra features.\n\n"
        "Go to **Profile → Premium** to subscribe.",
    followUps: ['How do I get Premium?', 'How much is Premium?'],
  ),

  // ── DATA / PRIVACY ──
  BotIntent(
    id: 'privacy',
    phrases: ['my data', 'data privacy', 'delete account', 'delete my data',
      'is my data safe', 'privacy policy', 'data security'],
    keywords: ['privacy', 'data', 'security', 'safe', 'delete'],
    response: "🔒 **Data & Privacy**\n\n"
        "Your data is securely stored with:\n"
        "• **Supabase** (PostgreSQL) — encrypted at rest\n"
        "• **Paystack** — PCI-DSS compliant payment processing\n"
        "• **Local storage** — encrypted with Flutter Secure Storage\n"
        "• **Screen protection** — prevents screenshots of sensitive content\n\n"
        "We never sell your data to third parties.\n\n"
        "To delete your account, please escalate to our support team and we'll process it within 48 hours.",
    followUps: ['Delete my account', 'Escalate to support team'],
  ),

  // ── CANCEL PREMIUM ──
  BotIntent(
    id: 'cancel',
    phrases: ['cancel subscription', 'cancel premium', 'stop subscription',
      'unsubscribe', 'stop charging', 'stop payment', 'end subscription',
      'cancel renewal', 'dont renew', "don't renew"],
    keywords: ['cancel', 'unsubscribe', 'stop'],
    response: "🔄 **Cancel Premium Subscription**\n\n"
        "Your Premium subscription automatically expires after 30 days — there's **no auto-renewal** that charges you again.\n\n"
        "Simply don't renew when it expires, and you'll go back to the free tier.\n\n"
        "Your Premium benefits remain active until the expiry date shown in **Profile → Premium**.\n\n"
        "If you were charged unexpectedly, please let me know and I'll escalate it.",
    followUps: ['I was charged unexpectedly', 'When does my premium expire?'],
  ),

  // ── PREMIUM EXPIRY ──
  BotIntent(
    id: 'expiry',
    phrases: ['when does premium expire', 'premium expiry', 'how long is premium',
      'premium duration', 'subscription end', 'remaining days'],
    keywords: ['expire', 'expiry', 'expiration', 'remaining', 'duration', 'renewal'],
    response: "📅 **Premium Subscription Duration**\n\n"
        "Premium lasts **30 days** from the date of purchase.\n\n"
        "To check your expiry date:\n"
        "1. Go to **Profile → Premium**\n"
        "2. Your renewal/expiry date is shown under \"Premium Active\"\n\n"
        "You'll receive a notification a few days before it expires.\n"
        "To continue, simply subscribe again from the Premium screen.",
  ),

  // ── MULTIPLE DEVICES ──
  BotIntent(
    id: 'devices',
    phrases: ['multiple devices', 'another phone', 'new phone', 'change phone',
      'log in elsewhere', 'two phones', 'share account'],
    keywords: ['device', 'devices', 'phone', 'tablet'],
    response: "📱 **Multiple Devices**\n\n"
        "Your AccelLearn account works on any device!\n\n"
        "• Just log in with the same email/password or Google account\n"
        "• Your Premium status, points, and streaks sync across devices\n"
        "• Settings (dark mode, biometrics) are device-specific\n\n"
        "💡 If you get a new phone, just install AccelLearn and log in — everything syncs automatically.",
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// BOT RESPONSE ENGINE
// ─────────────────────────────────────────────────────────────────────────────

const String kFallbackResponse =
    "I'm not sure I understand that question. 🤔\n\n"
    "Could you try rephrasing? Or pick one of these:\n"
    "• \"How do I get Premium?\"\n"
    "• \"Quiz Mode\"\n"
    "• \"Payment issue\"\n"
    "• \"Reset my password\"\n\n"
    "If I still can't help, just say **\"escalate\"** and I'll connect you with our support team.";

const String kEscalateMarker = "__ESCALATE__";

class BotResponse {
  final String text;
  final List<String> followUps;
  final String intentId;
  final bool isEscalation;

  const BotResponse({
    required this.text,
    this.followUps = const [],
    this.intentId = 'fallback',
    this.isEscalation = false,
  });
}

class SmartBotEngine {
  String? _lastIntentId;
  int _consecutiveFallbacks = 0;

  BotResponse getResponse(String input) {
    final lower = input.toLowerCase().trim();

    if (lower.isEmpty) {
      return const BotResponse(
        text: "Please type a message so I can help you! 😊",
        intentId: 'empty',
      );
    }

    // Score all intents
    double bestScore = 0;
    BotIntent? bestIntent;

    for (final intent in kBotIntents) {
      final s = intent.score(lower);

      // Context boost: if user's follow-up relates to last intent
      final contextBoost = (_lastIntentId != null &&
              _isRelatedFollowUp(lower, _lastIntentId!))
          ? 1.0
          : 0.0;

      final totalScore = s + contextBoost;

      if (totalScore > bestScore) {
        bestScore = totalScore;
        bestIntent = intent;
      }
    }

    // Threshold: need at least 1.0 score
    if (bestScore >= 1.0 && bestIntent != null) {
      _consecutiveFallbacks = 0;
      _lastIntentId = bestIntent.id;

      if (bestIntent.response == kEscalateMarker) {
        return BotResponse(
          text: '',
          intentId: 'escalate',
          isEscalation: true,
        );
      }

      return BotResponse(
        text: bestIntent.response,
        followUps: bestIntent.followUps,
        intentId: bestIntent.id,
      );
    }

    // Fallback
    _consecutiveFallbacks++;

    if (_consecutiveFallbacks >= 2) {
      _consecutiveFallbacks = 0;
      return const BotResponse(
        text: "I'm having trouble understanding your question. 😅\n\n"
            "Would you like me to **escalate this to our support team**? "
            "A real person will review your case and get back to you.\n\n"
            "Just say **\"escalate\"** or **\"yes\"** to proceed.",
        intentId: 'offer_escalate',
        followUps: ['Yes, escalate', 'No, let me rephrase'],
      );
    }

    return BotResponse(
      text: kFallbackResponse,
      intentId: 'fallback',
    );
  }

  /// Check if user input is a quick "yes" after escalation offer
  bool isAffirmative(String input) {
    final lower = input.toLowerCase().trim();
    return lower == 'yes' || lower == 'yeah' || lower == 'yep' ||
        lower == 'sure' || lower == 'ok' || lower == 'okay' ||
        lower == 'please' || lower == 'y' || lower.contains('yes') ||
        lower.contains('escalate') || lower.contains('connect me');
  }

  bool _isRelatedFollowUp(String input, String lastIntentId) {
    // Boost "how much" after premium intent, etc.
    if (lastIntentId == 'premium' &&
        (input.contains('how much') || input.contains('price') ||
         input.contains('cost'))) return true;
    if (lastIntentId == 'payment_issue' &&
        (input.contains('refund') || input.contains('money'))) return true;
    if (lastIntentId == 'bug' &&
        (input.contains('escalate') || input.contains('still'))) return true;
    return false;
  }

  void reset() {
    _lastIntentId = null;
    _consecutiveFallbacks = 0;
  }
}
